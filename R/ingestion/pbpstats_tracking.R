pbpstats_staging_guard <- function(con) {
  if (any(c('games', 'shot_attempts', 'possessions', 'lineups', 'datasets') %in% DBI::dbListTables(con)))
    stop('Tracking imports require a separate staging database; canonical warehouse rejected')
}

pbpstats_tracking_method <- function() {
  functions <- c('pbpstats_csv_inspect', 'pbpstats_contract_check', 'pbpstats_permission_check', 'pbpstats_utc_time',
                 'pbpstats_native_id', 'pbpstats_clock', 'pbpstats_unique_map',
                 'normalize_pbpstats_export', 'stage_pbpstats_export', 'pbpstats_install_stage_views')
  paste0('pbpstats-stage-v1-', substr(digest::digest(lapply(functions, function(n)
    body(get(n, mode = 'function', inherits = TRUE))), algo = 'sha256'), 1, 16))
}

pbpstats_reference <- function(con, contract, data) {
  # The supplied production connection must be opened read-only by the caller.
  # Only game IDs occurring in this export are queried; no reconstruction runs.
  fields <- contract$fields
  player_pairs <- unique(DBI::dbGetQuery(con, 'SELECT DISTINCT player_id,nba_player_id FROM sdv_nba_player_links ORDER BY ALL'))
  espn_players <- DBI::dbGetQuery(con, 'SELECT player_id canonical_id,replace(player_id,\'espn:\',\'\') native_id FROM players ORDER BY player_id')
  espn_players$namespace <- 'espn'
  nba_players <- data.frame(canonical_id = player_pairs$player_id,
                            native_id = sub('^nba:', '', player_pairs$nba_player_id), namespace = 'nba')
  # Keep ambiguous candidates visible to the matcher rather than picking one.
  players <- unique(rbind(espn_players, nba_players))
  team <- utils::read.csv('config/team_crosswalk.csv', colClasses = 'character')
  teams <- rbind(data.frame(canonical_id = paste0('espn:', team$espn_id), native_id = team$nba_id, namespace = 'nba'),
                 data.frame(canonical_id = paste0('espn:', team$espn_id), native_id = team$espn_id, namespace = 'espn'))
  game_unit <- 'game' %in% names(fields)
  ids <- if (game_unit) unique(pbpstats_native_id(data[[fields$game]], contract$namespaces$game, 'game')) else character()
  ids <- ids[!is.na(ids)]
  where <- if (!length(ids)) 'FALSE' else paste0('x.native_id IN (', paste(DBI::dbQuoteString(con, ids), collapse = ','), ')')
  # Both namespaces refer to existing reviewed game observations/bridges.
  games <- DBI::dbGetQuery(con, paste0("WITH x AS (
    SELECT game_id canonical_id,game_id native_id,'espn' namespace FROM games
    UNION ALL SELECT espn_game_id canonical_id,replace(nba_game_id,'nba:','') native_id,'nba' namespace FROM historical_game_links
  ) SELECT DISTINCT x.*,g.season,CAST(g.game_date AS VARCHAR) game_date,g.home_team_id,g.away_team_id
    FROM x JOIN games g ON x.canonical_id=g.game_id WHERE x.namespace=",
    DBI::dbQuoteString(con, if (game_unit) contract$namespaces$game else 'espn'), ' AND ', where, ' ORDER BY ALL'))
  canonical <- unique(games$canonical_id)
  condition <- if (!length(canonical)) 'FALSE' else paste0('game_id IN (', paste(DBI::dbQuoteString(con, canonical), collapse = ','), ')')
  rosters <- DBI::dbGetQuery(con, paste0('SELECT game_id,player_id,team_id,did_not_play FROM player_box_scores WHERE ', condition, ' ORDER BY ALL'))
  shots <- DBI::dbGetQuery(con, paste0('SELECT game_id,event_id,player_id,team_id,period,clock,points_attempted,made FROM certified_shot_attempts WHERE ', condition, ' ORDER BY game_id,event_id'))
  shots$clock_seconds <- pbpstats_clock(shots$clock, 'mmss_remaining')
  inputs <- DBI::dbGetQuery(con, 'SELECT dataset_id,sha256 FROM datasets ORDER BY dataset_id')
  seasons <- DBI::dbGetQuery(con, 'SELECT DISTINCT g.season,p.player_id FROM player_box_scores p JOIN games g USING(game_id) ORDER BY ALL')
  list(games = games, players = players, teams = teams, rosters = rosters, shots = shots,
       player_seasons = seasons,
       registered_input_fingerprint = digest::digest(inputs, algo = 'sha256'),
       team_crosswalk_sha256 = file_sha256('config/team_crosswalk.csv'),
       reference_builder_sha256 = digest::digest(body(pbpstats_reference), algo = 'sha256'))
}

pbpstats_install_stage_views <- function(con) {
  # Raw row values never become a public redistribution view. This is local
  # modeling access, at the source's actual grain and only under confirmed rights.
  DBI::dbExecute(con, paste0("CREATE OR REPLACE VIEW pbpstats_tracking_current AS
    SELECT o.*,s.observational_unit,s.method_id,s.permission_id,s.retention_until,s.modeling,s.derived_publication
    FROM pbpstats_tracking_observations o JOIN pbpstats_tracking_active a USING(import_id)
    JOIN pbpstats_tracking_snapshots s USING(import_id)
    WHERE s.method_id=", DBI::dbQuoteString(con, pbpstats_tracking_method()),
    " AND (s.retention_until IS NULL OR s.retention_until>CURRENT_TIMESTAMP)"))
  DBI::dbExecute(con, "CREATE OR REPLACE VIEW pbpstats_tracking_research_values AS
    WITH versions AS (SELECT observation_key,count(DISTINCT value_hash) n
      FROM pbpstats_tracking_current GROUP BY observation_key),
    candidates AS (SELECT o.*,row_number() OVER(PARTITION BY observation_key ORDER BY import_id,source_row) occurrence
      FROM pbpstats_tracking_current o JOIN versions USING(observation_key)
      WHERE versions.n=1 AND (o.identity_status='mapped' OR
        (o.identity_status='not_applicable' AND o.observational_unit='league_season')) AND o.modeling AND
        (o.shot_link_status='not_applicable' OR o.event_id IS NOT NULL))
    SELECT o.*,v.* EXCLUDE(import_id,source_row) FROM candidates o
    JOIN pbpstats_tracking_values v USING(import_id,source_row)
    WHERE occurrence=1 AND v.status IN ('observed','estimated','reconstructed')")
}

stage_pbpstats_export <- function(con, path, contract, permission, reference,
                                  cache_dir = 'data/raw/authorized/pbpstats_tracking',
                                  artifact_dir = 'data/processed/pbpstats_tracking/artifacts') {
  pbpstats_staging_guard(con)
  rights <- pbpstats_permission_check(permission)
  inspection <- pbpstats_csv_inspect(path); pbpstats_contract_check(contract, inspection$columns)
  if (is.null(contract$export_url) || !grepl('^https://tracking[.]pbpstats[.]com/[a-zA-Z0-9_/-]*$', contract$export_url))
    stop('Official export URL without credentials/query strings required')
  if (!is.list(contract$export_filters)) stop('Captured export filters required, including an explicit empty list')
  if (!is.null(contract$exported_at) && is.na(pbpstats_utc_time(contract$exported_at))) stop('Unverified export timestamp; omit unknown dates rather than invent one')
  contract_hash <- digest::digest(contract, algo = 'sha256')
  permission_hash <- digest::digest(permission, algo = 'sha256')
  reference_hash <- digest::digest(reference, algo = 'sha256')
  method <- pbpstats_tracking_method()
  import_id <- digest::digest(list(inspection$sha256, contract_hash, permission_hash, reference_hash, method), algo = 'sha256')
  if (DBI::dbExistsTable(con, 'pbpstats_tracking_snapshots')) {
    prior <- DBI::dbGetQuery(con, 'SELECT contract_hash FROM pbpstats_tracking_snapshots WHERE snapshot_sha256=?', params = list(inspection$sha256))
    if (nrow(prior) && any(prior$contract_hash != contract_hash)) stop('Previously stored export cannot be relabeled with another grain/schema/filter interpretation')
    prior_permission <- DBI::dbGetQuery(con, 'SELECT DISTINCT permission_hash FROM pbpstats_tracking_snapshots WHERE permission_id=?', params = list(permission$receipt_id))
    if (nrow(prior_permission) && any(prior_permission$permission_hash != permission_hash)) stop('Permission receipt ID changed; preserve old evidence and use a new reviewed receipt ID')
    existing <- DBI::dbGetQuery(con, 'SELECT * FROM pbpstats_tracking_snapshots WHERE import_id=?', params = list(import_id))
    if (nrow(existing)) {
      if (file_sha256(existing$artifact_receipt_path) != existing$artifact_receipt_sha256) stop('Tracking artifact receipt hash mismatch')
      artifacts <- readRDS(existing$artifact_receipt_path)
      if (!all(vapply(names(artifacts), function(p) identical(file_sha256(p), artifacts[[p]]), logical(1)))) stop('Immutable tracking cache/artifact hash mismatch')
      return(invisible(list(import_id = import_id, reused = TRUE, rows = nrow(inspection$data))))
    }
  }
  normalized <- normalize_pbpstats_export(inspection$data, contract, reference)
  dir.create(cache_dir, recursive = TRUE, showWarnings = FALSE)
  folder <- file.path(artifact_dir, import_id); dir.create(folder, recursive = TRUE, showWarnings = FALSE)
  raw_path <- file.path(cache_dir, paste0(inspection$sha256, '.csv'))
  immutable_copy <- function(from, to, expected) {
    if (!file.exists(to) && !file.copy(from, to, overwrite = FALSE)) stop('Cannot preserve source snapshot')
    if (!identical(file_sha256(to), expected)) stop('Immutable source/evidence path differs')
  }
  immutable_copy(path, raw_path, inspection$sha256)
  evidence <- file.path(cache_dir, paste0(permission$evidence_sha256, '-permission.txt'))
  immutable_copy(permission$evidence_path, evidence, permission$evidence_sha256)
  immutable_rds <- function(value, path) {
    if (file.exists(path)) {
      if (!identical(readRDS(path), value)) stop('Existing staging artifact differs; preserve and investigate')
    } else saveRDS(value, path)
  }
  immutable_rds(contract, file.path(folder, 'contract.rds')); immutable_rds(permission, file.path(folder, 'permission.rds'))
  immutable_rds(reference, file.path(folder, 'reference.rds'))
  normalized$observations$import_id <- import_id; normalized$values$import_id <- import_id
  for (name in names(normalized)) {
    target <- file.path(folder, paste0(name, '.parquet'))
    if (file.exists(target)) {
      if (!identical(as.data.frame(arrow::read_parquet(target)), normalized[[name]])) stop('Existing Parquet artifact differs')
    } else arrow::write_parquet(normalized[[name]], target)
  }
  artifact_paths <- c(raw_path, evidence, file.path(folder, c('contract.rds', 'permission.rds', 'reference.rds', 'observations.parquet', 'values.parquet')))
  artifact_receipt_path <- file.path(folder, 'artifact_hashes.rds')
  immutable_rds(setNames(vapply(artifact_paths, file_sha256, character(1)), artifact_paths), artifact_receipt_path)
  snapshot <- data.frame(import_id = import_id, snapshot_sha256 = inspection$sha256,
    provider = 'pbpstats_tracking', observational_unit = contract$observational_unit,
    schema_id = contract$schema_id, contract_hash = contract_hash, permission_id = permission$receipt_id,
    permission_hash = permission_hash, reference_hash = reference_hash, method_id = method,
    raw_path = raw_path, artifact_receipt_path = artifact_receipt_path,
    artifact_receipt_sha256 = file_sha256(artifact_receipt_path), export_url = contract$export_url,
    export_filters_json = as.character(jsonlite::toJSON(contract$export_filters, auto_unbox = TRUE, null = 'null')),
    exported_at = if (is.null(contract$exported_at)) NA_character_ else contract$exported_at,
    imported_at = Sys.time(), retention_until = rights$retention_until, modeling = rights$modeling,
    derived_publication = rights$derived_publication, independent = FALSE, stringsAsFactors = FALSE)
  DBI::dbWithTransaction(con, {
    if (!DBI::dbExistsTable(con, 'pbpstats_tracking_snapshots')) {
      DBI::dbWriteTable(con, 'pbpstats_tracking_snapshots', snapshot[FALSE, ])
      DBI::dbExecute(con, 'CREATE UNIQUE INDEX pbpstats_snapshot_pk ON pbpstats_tracking_snapshots(import_id)')
      for (name in names(normalized)) {
        table <- paste0('pbpstats_tracking_', name)
        DBI::dbWriteTable(con, table, normalized[[name]][FALSE, ])
        key <- if (name == 'values') 'import_id,source_row,metric' else 'import_id,source_row'
        DBI::dbExecute(con, paste0('CREATE UNIQUE INDEX pbpstats_', name, '_pk ON ', table, '(', key, ')'))
      }
      DBI::dbExecute(con, 'CREATE TABLE pbpstats_tracking_active(snapshot_sha256 VARCHAR PRIMARY KEY,import_id VARCHAR UNIQUE)')
    }
    DBI::dbAppendTable(con, 'pbpstats_tracking_snapshots', snapshot)
    for (name in names(normalized)) DBI::dbAppendTable(con, paste0('pbpstats_tracking_', name), normalized[[name]])
    DBI::dbExecute(con, 'INSERT INTO pbpstats_tracking_active VALUES (?,?) ON CONFLICT(snapshot_sha256) DO UPDATE SET import_id=excluded.import_id', params = list(inspection$sha256, import_id))
    pbpstats_install_stage_views(con)
  })
  invisible(list(import_id = import_id, reused = FALSE, rows = nrow(inspection$data)))
}

pbpstats_tracking_reports <- function(con, out) {
  pbpstats_staging_guard(con); dir.create(out, recursive = TRUE, showWarnings = FALSE)
  pbpstats_install_stage_views(con)
  queries <- list(
    identity = 'SELECT observational_unit,season,identity_status,shot_link_status,count(*) observations,count(DISTINCT game_id) matched_games,count(DISTINCT player_id) matched_players,count(event_id) matched_shots FROM pbpstats_tracking_current GROUP BY ALL ORDER BY ALL',
    metrics = 'SELECT o.season,o.observational_unit,v.metric,v.unit,v.epistemic_kind,v.status,count(*) observations FROM pbpstats_tracking_current o JOIN pbpstats_tracking_values v USING(import_id,source_row) GROUP BY ALL ORDER BY ALL',
    player_coverage = 'SELECT season,player_id,observational_unit,count(*) source_observations,count(DISTINCT game_id) games,count(event_id) shot_links FROM pbpstats_tracking_current GROUP BY ALL ORDER BY ALL',
    conflicts = 'SELECT observation_key,count(DISTINCT value_hash) versions,count(*) source_records FROM pbpstats_tracking_current GROUP BY observation_key HAVING count(DISTINCT value_hash)>1 ORDER BY observation_key',
    research = 'SELECT season,observational_unit,metric,status,count(*) usable_values,count(DISTINCT game_id) games,count(DISTINCT player_id) players,count(DISTINCT event_id) linked_event_ids_within_scope FROM pbpstats_tracking_research_values GROUP BY ALL ORDER BY ALL')
  # Restricted derived diagnostics stay private unless explicitly cleared.
  for (name in names(queries)) utils::write.csv(DBI::dbGetQuery(con, queries[[name]]), file.path(out, paste0(name, '.csv')), row.names = FALSE, na = '')
  invisible(queries)
}
