# Read-only preservation proof. Does not rerun reconstruction or hash raw history.
source('scripts/load.R')
folder <- 'data/processed/phase5'; dir.create(folder, recursive = TRUE, showWarnings = FALSE)
path <- 'data/processed/nba.duckdb'
sha <- file_sha256(path)
prior <- readRDS('data/processed/provider_pilot_2026-10-31_v2/receipt.rds')
stopifnot(identical(sha, prior$warehouse_sha256))
receipt <- file.path(folder, 'baseline.rds')
if (file.exists(receipt)) {
  stopifnot(identical(readRDS(receipt)$warehouse_sha256, sha))
  cat('Verified preserved Phase 5 baseline; no database queries repeated\n')
  quit(status = 0)
}
con <- DBI::dbConnect(duckdb::duckdb(), dbdir = path, read_only = TRUE)
tryCatch({
  sql <- c(games = 'SELECT count(*) n FROM games',
           canonical_shots = 'SELECT count(*) n FROM shot_attempts',
           certified_shots = 'SELECT count(*) n FROM certified_shot_attempts',
           fully_reconciled_games = "WITH checks AS (SELECT game_id,bool_and(passed IS TRUE) agrees,bool_and(independent IS TRUE) independent,count(*) n FROM reconciliation_checks GROUP BY game_id) SELECT count(*) n FROM checks JOIN reconstruction_status r USING(game_id) WHERE agrees AND independent AND n=20 AND r.possessions_status='reconciled' AND r.lineups_status='reconciled'",
           registered_inputs = 'SELECT count(*) n FROM datasets')
  counts <- vapply(sql, function(q) as.numeric(DBI::dbGetQuery(con, q)$n), numeric(1))
  stopifnot(identical(unname(counts), c(36426, 3641807, 3040069, 9669, 10981)))
  inputs <- DBI::dbGetQuery(con, 'SELECT dataset_id,sha256 FROM datasets ORDER BY dataset_id')
  saveRDS(list(warehouse_sha256 = sha, counts = counts, registered_inputs = inputs,
               source_revision = '11e8b54', production_opened_read_only = TRUE), receipt)
  print(counts)
  for (t in c('games', 'historical_games', 'historical_game_links', 'sdv_nba_player_links',
              'player_box_scores', 'certified_shot_attempts', 'shot_recovery_candidates')) {
    cat('\n', t, '\n'); print(DBI::dbGetQuery(con, paste('DESCRIBE', t))[, c('column_name', 'column_type')])
  }
}, finally = DBI::dbDisconnect(con, shutdown = TRUE))
