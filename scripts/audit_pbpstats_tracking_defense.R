# Read-only audit of the inspected singleton league Defense pilot. No retrieval,
# production writes, new identifier mappings, or expansion into events.
source('scripts/load.R')
args <- commandArgs(trailingOnly = TRUE)
stage_path <- if (length(args)) args[1] else 'data/processed/pbpstats_tracking/staging.duckdb'
out <- if (length(args) > 1L) args[2] else 'data/processed/pbpstats_tracking/defense_audit'
con <- DBI::dbConnect(duckdb::duckdb(), dbdir = stage_path, read_only = TRUE)
result <- tryCatch({
  pbpstats_staging_guard(con)
  snapshot <- DBI::dbGetQuery(con, "SELECT s.* FROM pbpstats_tracking_snapshots s
    JOIN pbpstats_tracking_active a USING(import_id)
    WHERE s.schema_id='tracking-league-defense-table-v1'")
  if (nrow(snapshot) != 1L) stop('Select a staging database containing exactly one active Defense pilot')
  stopifnot(identical(snapshot$method_id, pbpstats_tracking_method()),
    identical(snapshot$observational_unit, 'league_season'), !snapshot$independent)
  stopifnot(file_sha256(snapshot$artifact_receipt_path) == snapshot$artifact_receipt_sha256)
  artifacts <- readRDS(snapshot$artifact_receipt_path)
  stopifnot(all(vapply(names(artifacts), function(p) identical(file_sha256(p), artifacts[[p]]), logical(1))))
  folder <- dirname(snapshot$artifact_receipt_path)
  contract <- readRDS(file.path(folder, 'contract.rds'))
  permission <- readRDS(file.path(folder, 'permission.rds'))
  rights <- pbpstats_permission_check(permission)
  inspection <- pbpstats_csv_inspect(snapshot$raw_path)
  pbpstats_contract_check(contract, inspection$columns)
  checks <- pbpstats_league_defense_checks(inspection$data)
  normalized <- normalize_pbpstats_export(inspection$data, contract, readRDS(file.path(folder, 'reference.rds')))
  stopifnot(identical(normalized$observations$identity_status, 'not_applicable'),
    all(is.na(normalized$observations[c('game_id', 'player_id', 'team_id', 'event_id')])))
  values <- DBI::dbGetQuery(con, 'SELECT * FROM pbpstats_tracking_values WHERE import_id=?', params = list(snapshot$import_id))
  usable <- DBI::dbGetQuery(con, 'SELECT count(*) n FROM pbpstats_tracking_research_values WHERE import_id=?', params = list(snapshot$import_id))$n
  stopifnot(nrow(values) == 8L, all(values$status %in% c('observed', 'reconstructed')),
    rights$modeling, rights$derived_publication, usable == 8L)
  list(snapshot = snapshot, contract = contract, checks = checks, values = values,
       usable = usable, permission_evidence_kind = permission$evidence_kind)
}, finally = DBI::dbDisconnect(con, shutdown = TRUE))

# Counts establish the warehouse's available comparison scope, not the provider's
# actual included games. The source CSV supplies no game count or included IDs.
prod <- DBI::dbConnect(duckdb::duckdb(), dbdir = 'data/processed/nba.duckdb', read_only = TRUE)
context <- tryCatch({
  type <- c('Regular Season' = 2L, 'Playoffs' = 3L, 'Play In' = 5L)[[result$contract$scope_fields$season_type]]
  list(scope = DBI::dbGetQuery(prod, 'SELECT count(DISTINCT g.game_id) games,count(*) team_boxes,
       count(DISTINCT t.team_id) teams FROM games g JOIN team_box_scores t USING(game_id)
       WHERE g.season=? AND g.season_type=?', params = list(result$contract$scope_fields$season, type)),
       team_columns = DBI::dbListFields(prod, 'team_box_scores'),
       player_columns = DBI::dbListFields(prod, 'player_box_scores'))
}, finally = DBI::dbDisconnect(prod, shutdown = TRUE))

metrics <- vapply(result$contract$metrics, function(m) m$metric, character(1))
comparison <- data.frame(metric = metrics, status = 'not_comparable', independent = FALSE,
  reason = c('Canonical boxes do not contain steals', 'Canonical boxes do not contain blocks',
    'Canonical boxes contain total rebounds, not defensive rebounds',
    rep('Provider rim/exposure definitions and included observations not established', 3),
    'Provider possession definition and game inclusion not established; certified warehouse subset differs',
    'Provider rim/exposure and possession definitions not established'))
stopifnot(!any(c('steals', 'blocks', 'defensive_rebounds') %in% context$team_columns),
          !any(c('steals', 'blocks', 'defensive_rebounds') %in% context$player_columns))
summary <- data.frame(season = result$contract$scope_fields$season,
  season_type = result$contract$scope_fields$season_type, observational_unit = 'league_season',
  source_rows = 1L, source_columns = 8L, source_missing_cells = sum(result$values$status == 'source_missing'),
  arithmetic_checks = nrow(result$checks), arithmetic_checks_passed = sum(result$checks$passed %in% TRUE),
  matched_games = 0L, matched_players = 0L, linked_shots = 0L,
  identity_status = 'not_applicable', usable_aggregate_values = result$usable,
  comparable_warehouse_metrics = 0L, source_inclusion_coverage = 'unknown',
  attribution = 'PBP Stats Tracking, https://tracking.pbpstats.com/')
dir.create(out, recursive = TRUE, showWarnings = FALSE)
utils::write.csv(result$checks, file.path(out, 'arithmetic_checks.csv'), row.names = FALSE, na = '')
utils::write.csv(comparison, file.path(out, 'warehouse_comparison.csv'), row.names = FALSE)
utils::write.csv(summary, file.path(out, 'pilot_summary.csv'), row.names = FALSE)
saveRDS(list(summary = summary, comparison = comparison, context = context,
  raw_sha256 = result$snapshot$snapshot_sha256, import_id = result$snapshot$import_id,
  evidence_kind = result$permission_evidence_kind, artifact_hashes = artifacts,
  audit_method_sha256 = file_sha256('scripts/audit_pbpstats_tracking_defense.R'),
  arithmetic_method_sha256 = digest::digest(body(pbpstats_league_defense_checks), algo = 'sha256'),
  audited_at = Sys.time()), file.path(out, 'audit_receipt.rds'))
if (!all(result$checks$passed %in% TRUE)) stop('Pilot arithmetic has unresolved checks; see private audit')
cat('One league aggregate; eight usable values; nine internal checks passed.\n')
cat('Zero comparable warehouse metrics or event/player links; no coverage percentage established.\n')
