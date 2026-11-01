# Offline preparation only: no HTTP, provider credentials or warehouse writes.
source('scripts/load.R')
args <- commandArgs(trailingOnly = TRUE)
db_path <- if (length(args)) args[1] else 'data/processed/nba.duckdb'
out <- if (length(args) > 1L) args[2] else 'data/processed/provider_pilot_2026-10-31_v2'
dir.create(out, recursive = TRUE, showWarnings = FALSE)
sha <- file_sha256(db_path)
receipt_path <- file.path(out, 'receipt.rds')
method <- digest::digest(list(body(provider_pilot_cohort), body(dunkapi_pilot_requests), body(dunkapi_cost),
                             readLines('scripts/prepare_provider_pilots.R')), algo = 'sha256')
if (file.exists(receipt_path)) {
  old <- readRDS(receipt_path)
  if (!identical(old$warehouse_sha256, sha) || !identical(old$method_sha256, method))
    stop('Inputs changed; use a separately versioned pilot directory rather than overwrite the snapshot')
  if (!all(vapply(names(old$artifact_hashes), function(p)
      identical(file_sha256(p), old$artifact_hashes[[p]]), logical(1)))) stop('Pilot artifact hash mismatch')
  cat('Verified cached offline pilot; no queries or requests repeated\n'); quit(status = 0)
}
con <- DBI::dbConnect(duckdb::duckdb(), dbdir = db_path, read_only = TRUE)
tryCatch({
  DBI::dbExecute(con, 'SET threads=4')
  games <- DBI::dbGetQuery(con, "WITH p AS (
    SELECT game_id,count(*) pbp_events,max(period) max_period FROM pbp_events GROUP BY game_id
  ), s AS (
    SELECT game_id,count(*) certified_attempts FROM certified_shot_attempts GROUP BY game_id
  ), u AS (
    SELECT game_id,count(*) noncertified_attempts FROM shot_recovery_candidates
    WHERE certification_status!='certified' GROUP BY game_id
  ) SELECT g.game_id,g.season,CAST(g.game_date AS VARCHAR) game_date,g.season_type,
    g.home_team_id,g.away_team_id,coalesce(p.pbp_events,0) pbp_events,p.max_period,
    coalesce(s.certified_attempts,0) certified_attempts,coalesce(u.noncertified_attempts,0) noncertified_attempts
    FROM games g LEFT JOIN p USING(game_id) LEFT JOIN s USING(game_id) LEFT JOIN u USING(game_id)
    WHERE g.completed ORDER BY g.game_date,g.game_id")
  cohort <- provider_pilot_cohort(games)
  requests <- dunkapi_pilot_requests(cohort)
  # Snapshot exact local observations and provenance privately for later comparison.
  ids <- paste(DBI::dbQuoteString(con, cohort$game_id), collapse = ',')
  tables <- c('games', 'team_box_scores', 'player_box_scores', 'pbp_events',
              'shot_recovery_candidates', 'certified_shot_attempts', 'reconstruction_status')
  evidence <- setNames(lapply(tables, function(t) {
    z <- DBI::dbGetQuery(con, paste0('SELECT * FROM ', DBI::dbQuoteIdentifier(con, t),
                                   ' WHERE game_id IN (', ids, ')'))
    z[do.call(order, z[intersect(c('game_id', 'event_order', 'event_id', 'team_id', 'player_id'), names(z))]), , drop = FALSE]
  }), tables)
  sources <- DBI::dbGetQuery(con, 'SELECT dataset_id,sha256 FROM datasets ORDER BY dataset_id')
  saveRDS(list(evidence = evidence, registered_input_hashes = sources), file.path(out, 'local_evidence.rds'))
  utils::write.csv(cohort, file.path(out, 'cohort.csv'), row.names = FALSE, na = '')
  utils::write.csv(requests, file.path(out, 'requests.csv'), row.names = FALSE, na = '')
  artifacts <- file.path(out, c('local_evidence.rds', 'cohort.csv', 'requests.csv'))
  hashes <- setNames(vapply(artifacts, file_sha256, character(1)), artifacts)
  stopifnot(identical(file_sha256(db_path), sha))
  saveRDS(list(warehouse_sha256 = sha, method_sha256 = method, artifact_hashes = hashes,
               registered_inputs = nrow(sources), maximum_credits = sum(requests$maximum_credits),
               provider_calls = 0L, warehouse_opened_read_only = TRUE), receipt_path)
  cat('Prepared', nrow(cohort), 'games;', sum(requests$maximum_credits),
      'maximum hypothetical credits; zero provider calls; warehouse SHA unchanged\n')
  print(cohort[, c('stratum', 'season', 'game_id', 'season_type', 'max_period')])
}, finally = DBI::dbDisconnect(con, shutdown = TRUE))
