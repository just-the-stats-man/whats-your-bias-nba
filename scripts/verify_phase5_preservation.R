# Fresh byte-level preservation check, without rebuilding or republishing data.
source('scripts/load.R')
baseline <- readRDS('data/processed/phase5/baseline.rds')
sha <- file_sha256('data/processed/nba.duckdb')
con <- DBI::dbConnect(duckdb::duckdb(), dbdir = 'data/processed/nba.duckdb', read_only = TRUE)
tryCatch({
  inputs <- DBI::dbGetQuery(con, 'SELECT dataset_id,sha256 FROM datasets ORDER BY dataset_id')
  previous <- utils::read.csv('docs/phase4/final_integrity.csv')
  older <- utils::read.csv('docs/phase3/final_integrity.csv')
  checks <- data.frame(check = c('production_database_byte_identical', 'registered_input_inventory_unchanged',
    'preserved_phase4_integrity_report', 'all_phase3_checks_retained', 'physical_method_unchanged',
    'terminal_shot_method_unchanged', 'roster_shot_method_unchanged', 'no_tracking_source_tables_in_production'),
    passed = c(identical(sha, baseline$warehouse_sha256), identical(inputs, baseline$registered_inputs),
      nrow(previous) == 259L && all(previous$passed), nrow(older) == 152L && all(older$check %in% previous$check),
      identical(reconstruction_version, 'pl-v1-74d5a845d796'),
      identical(phase4_shot_method(), 'terminal-shots-v1-13cf0a36d3d81973'),
      identical(roster_projection_method(), 'terminal-roster-shots-v1-fd928228589f6467'),
      !any(grepl('^pbpstats_tracking_', DBI::dbListTables(con)))))
  dir.create('docs/phase5', recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(checks, 'docs/phase5/preservation_checks.csv', row.names = FALSE)
  stopifnot(all(checks$passed))
  cat(nrow(checks), 'fresh preservation checks passed;', nrow(inputs), 'registered inputs unchanged.\n')
  cat('The 259-check production audit is preserved, not re-executed or replaced by this bounded check.\n')
}, finally = DBI::dbDisconnect(con, shutdown = TRUE))
