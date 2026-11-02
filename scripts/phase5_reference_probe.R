# Local reference engineering check only; these are not provider observations.
source('scripts/load.R')
con <- DBI::dbConnect(duckdb::duckdb(), dbdir = 'data/processed/nba.duckdb', read_only = TRUE)
tryCatch({
  ids <- utils::read.csv('data/processed/provider_pilot_2026-10-31_v2/cohort.csv', colClasses = 'character')
  id <- ids$game_id[ids$stratum == 'modern_certified_controls'][4]
  link <- DBI::dbGetQuery(con, 'SELECT nba_game_id FROM historical_game_links WHERE espn_game_id=?', params = list(id))
  stopifnot(nrow(link) == 1L)
  f <- list(fields = list(game = 'game'), namespaces = list(game = 'nba'))
  reference <- pbpstats_reference(con, f, data.frame(game = sub('^nba:', '', link$nba_game_id)))
  stopifnot(identical(reference$games$canonical_id, id), nrow(reference$rosters) > 0, nrow(reference$shots) > 0)
  saveRDS(reference, 'data/processed/phase5/reference_probe.rds')
  cat('Read-only native NBA/canonical bridge checked;', nrow(reference$games), 'game,',
      nrow(reference$rosters), 'roster rows,', nrow(reference$shots), 'existing certified shots. Zero provider observations.\n')
}, finally = DBI::dbDisconnect(con, shutdown = TRUE))
