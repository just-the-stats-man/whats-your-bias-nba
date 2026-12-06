# Build a private publication candidate from one frozen read-only input.
source('scripts/load.R')
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 4L || !args[1] %in% c('duckdb', 'parquet'))
  stop('Usage: Rscript scripts/build_publication.R duckdb|parquet INPUT NEW_OUTPUT_DIR SNAPSHOT_UTC')
input_path <- normalizePath(args[2], winslash = '/', mustWork = TRUE)
out <- args[3]
snapshot <- pbpstats_utc_time(args[4])
if (!grepl('Z$', args[4]) || is.na(snapshot) || snapshot > Sys.time())
  stop('Supply the known input snapshot timestamp in ISO UTC format')
if (file.exists(out)) stop('Choose a new output directory to retain existing snapshots')
inputs <- read_publication_inputs(input_path, args[1])
if (as.Date(snapshot) < max(inputs$games$game_date)) stop('Snapshot predates its latest game')
tables <- build_publication_tables(inputs)
dir.create(dirname(out), showWarnings = FALSE, recursive = TRUE)
staged <- tempfile('publication-', tmpdir = dirname(out))
if (!dir.create(staged)) stop('Cannot create staging directory')
paths <- file.path(staged, paste0(names(tables), '.parquet'))
release <- list(
  schema_version = '1.0.0', source_format = args[1], source_snapshot_utc = args[4],
  latest_box_game_date = as.character(max(inputs$games$game_date)),
  built_utc = format(Sys.time(), '%Y-%m-%dT%H:%M:%SZ', tz = 'UTC'),
  current_season_presentation = FALSE, distribution = 'private_candidate',
  method_sha256 = file_sha256('R/analysis/publication.R'),
  input_tables_sha256 = as.list(vapply(inputs, digest::digest, character(1), algo = 'sha256'))
)
for (i in seq_along(tables)) {
  tables[[i]]$snapshot_utc <- args[4]
  arrow::write_parquet(tables[[i]], paths[i])
}
release$tables <- setNames(lapply(seq_along(paths), function(i) list(
  file = basename(paths[i]), rows = nrow(tables[[i]]), sha256 = file_sha256(paths[i]))), names(tables))
jsonlite::write_json(release, file.path(staged, 'manifest.json'), auto_unbox = TRUE, pretty = TRUE)
if (file.exists(out) || !file.rename(staged, out)) stop('Could not promote complete snapshot from ', staged)
cat('Built', length(tables), 'league-wide publication relations at', out, '\n')
