# One official export in, private staging/reports out. No network or credentials.
source('scripts/load.R')
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 2L || !args[1] %in% c('inspect', 'import'))
  stop('Usage: Rscript scripts/pbpstats_tracking.R inspect EXPORT.csv | import EXPORT.csv CONTRACT.json PERMISSION.json [STAGE.duckdb]')
inspection <- pbpstats_csv_inspect(args[2])
if (args[1] == 'inspect') {
  dir.create('data/processed/pbpstats_tracking', recursive = TRUE, showWarnings = FALSE)
  output <- file.path('data/processed/pbpstats_tracking', paste0('inspection-', inspection$sha256, '.json'))
  jsonlite::write_json(inspection[setdiff(names(inspection), 'data')], output, auto_unbox = TRUE, pretty = TRUE)
  cat('Inspected', inspection$rows, 'rows;', length(inspection$columns), 'columns. Private schema inventory:', output, '\n')
  quit(status = 0)
}
if (length(args) < 4L) stop('Reviewed contract and written permission receipt required')
contract <- jsonlite::read_json(args[3], simplifyVector = FALSE)
permission <- jsonlite::read_json(args[4], simplifyVector = FALSE)
pbpstats_contract_check(contract, inspection$columns); pbpstats_permission_check(permission)
stage_path <- if (length(args) >= 5L) args[5] else 'data/processed/pbpstats_tracking/staging.duckdb'
production <- normalizePath('data/processed/nba.duckdb', winslash = '/', mustWork = TRUE)
if (tolower(normalizePath(stage_path, winslash = '/', mustWork = FALSE)) == tolower(production)) stop('Production database path rejected')
if (file.exists(stage_path)) {
  probe <- DBI::dbConnect(duckdb::duckdb(), dbdir = stage_path, read_only = TRUE)
  tryCatch(pbpstats_staging_guard(probe), finally = DBI::dbDisconnect(probe, shutdown = TRUE))
}
prod <- DBI::dbConnect(duckdb::duckdb(), dbdir = production, read_only = TRUE)
reference <- tryCatch(pbpstats_reference(prod, contract, inspection$data), finally = DBI::dbDisconnect(prod, shutdown = TRUE))
dir.create(dirname(stage_path), recursive = TRUE, showWarnings = FALSE)
con <- DBI::dbConnect(duckdb::duckdb(), dbdir = stage_path)
tryCatch({
  result <- stage_pbpstats_export(con, args[2], contract, permission, reference)
  pbpstats_tracking_reports(con, 'data/processed/pbpstats_tracking/reports')
  cat('Staged', result$rows, 'source records; reused:', result$reused, '\n')
}, finally = DBI::dbDisconnect(con, shutdown = TRUE))
