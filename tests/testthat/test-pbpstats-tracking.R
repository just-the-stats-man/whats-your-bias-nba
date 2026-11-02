withr::local_dir(Sys.getenv('WYB_ROOT'))

# Entirely synthetic schema and records. No real paid export is bundled or inferred.
pbpstats_test_fixture <- function(folder) {
  data <- data.frame(gid = '0022300001', pid = '2544', tid = '1610612747', event = 'e1',
                     season = '2023-24', period = '1', clock = '11:00', made = '1', value = '2',
                     bucket = '2-4 feet', dribbles = '0', touch = '2.4', difficulty = '0.45', stringsAsFactors = FALSE)
  path <- file.path(folder, 'synthetic.csv'); utils::write.csv(data, path, row.names = FALSE)
  contract <- list(provider = 'pbpstats_tracking', configured = TRUE, source_schema_verified = TRUE,
    schema_id = 'SYNTHETIC_TEST_ONLY', schema_evidence = 'Synthetic offline fixture, not provider schema',
    observational_unit = 'shot', columns = names(data), key_columns = c('gid', 'event'),
    fields = list(game = 'gid', player = 'pid', team = 'tid', shot = 'event', season = 'season',
                  period = 'period', clock = 'clock', made = 'made', points_attempted = 'value'),
    namespaces = list(game = 'nba', player = 'nba', team = 'nba'), clock_format = 'mmss_remaining',
    shot_id_namespace = 'canonical_event_id', made_true = '1', made_false = '0', missing_labels = c('', 'N/A'),
    export_url = 'https://tracking.pbpstats.com/', export_filters = list(synthetic = TRUE),
    metrics = list(
      list(metric = 'proximity_bucket', column = 'bucket', kind = 'observed_category', type = 'category', unit = 'feet_interval',
           allowed_values = c('0 feet', '2-4 feet', '4-6 feet'), definition_reference = 'synthetic category dictionary'),
      list(metric = 'dribbles', column = 'dribbles', kind = 'observed_numeric', type = 'integer', unit = 'count', range = c(0, 100), definition_reference = 'synthetic count dictionary'),
      list(metric = 'touch_seconds', column = 'touch', kind = 'observed_numeric', type = 'number', unit = 'seconds', range = c(0, 100), definition_reference = 'synthetic duration dictionary'),
      list(metric = 'difficulty', column = 'difficulty', kind = 'provider_estimate', type = 'number', unit = 'probability', range = c(0, 1), definition_reference = 'synthetic model dictionary')))
  evidence <- file.path(folder, 'SYNTHETIC_PERMISSION.txt'); writeLines('Synthetic offline test evidence. No real data rights asserted.', evidence)
  rights <- as.list(setNames(rep('unknown', 8), c('manual_export', 'local_storage', 'retain_after_cancellation', 'modeling',
    'derived_publication', 'automated_download', 'bulk_export', 'raw_redistribution')))
  rights[c('manual_export', 'local_storage', 'retain_after_cancellation', 'modeling')] <- 'confirmed_permitted'
  permission <- list(provider = 'pbpstats_tracking', approved = TRUE, receipt_id = 'SYNTHETIC_ONLY',
    access_method = 'official_manual_export', evidence_path = evidence, evidence_sha256 = file_sha256(evidence), rights = rights)
  reference <- list(
    games = data.frame(canonical_id = 'g1', native_id = '0022300001', namespace = 'nba', season = '2023-24',
                        game_date = '2023-10-24', home_team_id = 'espn:13', away_team_id = 'espn:9'),
    players = data.frame(canonical_id = 'espn:1966', native_id = '2544', namespace = 'nba'),
    teams = data.frame(canonical_id = c('espn:13', 'espn:9'), native_id = c('1610612747', '1610612744'), namespace = 'nba'),
    rosters = data.frame(game_id = 'g1', player_id = 'espn:1966', team_id = 'espn:13', did_not_play = FALSE),
    shots = data.frame(game_id = 'g1', event_id = 'e1', player_id = 'espn:1966', team_id = 'espn:13',
                       period = 1L, clock_seconds = 660, points_attempted = 2L, made = TRUE),
    player_seasons = data.frame(season = '2023-24', player_id = 'espn:1966'))
  list(data = data, path = path, contract = contract, permission = permission, reference = reference)
}
pbpstats_test_stage <- function(con, f, folder) stage_pbpstats_export(con, f$path, f$contract, f$permission, f$reference,
  cache_dir = file.path(folder, 'private_raw'), artifact_dir = file.path(folder, 'private_artifacts'))

testthat::test_that('CSV inspection preserves native IDs, zeros, labels and schema boundaries', {
  folder <- withr::local_tempdir(); f <- pbpstats_test_fixture(folder)
  x <- pbpstats_csv_inspect(f$path)
  testthat::expect_identical(x$data$gid, '0022300001')
  testthat::expect_identical(x$data$dribbles, '0')
  testthat::expect_equal(x$sha256, file_sha256(f$path))
  bytes <- readBin(f$path, 'raw', n = file.info(f$path)$size)
  while (tail(bytes, 1) %in% as.raw(c(10, 13))) bytes <- head(bytes, -1)
  writeBin(bytes, f$path); before <- file_sha256(f$path)
  no_eol <- pbpstats_csv_inspect(f$path)
  testthat::expect_true(no_eol$parser_terminal_newline_added)
  testthat::expect_identical(no_eol$data, x$data)
  testthat::expect_identical(file_sha256(f$path), before)
  testthat::expect_error(pbpstats_contract_check(f$contract, c(names(f$data), 'new_field')), 'Unexpected')
  bad <- f$contract; bad$configured <- FALSE
  testthat::expect_error(pbpstats_contract_check(bad, names(f$data)), 'configured')
  bad <- f$contract; bad$missing_labels <- c('', '0')
  testthat::expect_error(pbpstats_contract_check(bad, names(f$data)), 'Recorded zero')
  bad <- f$contract; bad$metrics[[1]]$type <- 'number'
  testthat::expect_error(pbpstats_contract_check(bad, names(f$data)), 'Categories')
  writeLines('id,id\n1,2', f$path)
  testthat::expect_error(pbpstats_csv_inspect(f$path), 'duplicate CSV headers')
  writeLines('id,value\n1,"unterminated', f$path)
  testthat::expect_error(pbpstats_csv_inspect(f$path))
})

testthat::test_that('Tracking values keep observations, categories, missingness and estimates separate', {
  folder <- withr::local_tempdir(); f <- pbpstats_test_fixture(folder)
  x <- normalize_pbpstats_export(f$data, f$contract, f$reference)
  testthat::expect_equal(x$observations$identity_status, 'mapped')
  testthat::expect_equal(x$observations$event_id, 'e1')
  testthat::expect_equal(x$observations$shot_link_status, 'verified_event_id')
  testthat::expect_equal(x$values$status, c('observed', 'observed', 'observed', 'estimated'))
  testthat::expect_true(is.na(x$values$numeric_value[1]))
  testthat::expect_equal(x$values$category_value[1], '2-4 feet')
  testthat::expect_equal(x$values$numeric_value[2], 0)
  f$data$touch <- ''; f$data$dribbles <- '-1'; f$data$difficulty <- 'Inf'
  x <- normalize_pbpstats_export(f$data, f$contract, f$reference)
  testthat::expect_equal(x$values$status, c('observed', 'failed_validation', 'source_missing', 'failed_validation'))
  testthat::expect_true(all(is.na(x$values$numeric_value[2:4])))
  testthat::expect_true(grepl('"touch":""', x$observations$raw_record_json, fixed = TRUE))
})

testthat::test_that('Mappings reject ambiguity, missing IDs and roster/season contradictions', {
  folder <- withr::local_tempdir(); f <- pbpstats_test_fixture(folder)
  z <- f$data; z$pid <- ''
  testthat::expect_equal(normalize_pbpstats_export(z, f$contract, f$reference)$observations$identity_status, 'source_missing_identifier')
  z <- f$data; z$pid <- '999'
  testthat::expect_equal(normalize_pbpstats_export(z, f$contract, f$reference)$observations$identity_status, 'unmatched_identifier')
  z <- f$data; z$season <- '2022-23'
  testthat::expect_equal(normalize_pbpstats_export(z, f$contract, f$reference)$observations$identity_status, 'season_disagreement')
  ref <- f$reference; ref$rosters$did_not_play <- TRUE
  testthat::expect_equal(normalize_pbpstats_export(f$data, f$contract, ref)$observations$identity_status, 'roster_disagreement')
  ref <- f$reference; ref$players <- rbind(ref$players, transform(ref$players, canonical_id = 'espn:other'))
  testthat::expect_equal(normalize_pbpstats_export(f$data, f$contract, ref)$observations$identity_status, 'ambiguous_identifier')
  ref <- f$reference; ref$players <- rbind(ref$players, transform(ref$players, native_id = '999'))
  testthat::expect_equal(normalize_pbpstats_export(f$data, f$contract, ref)$observations$identity_status, 'ambiguous_identifier')
  z <- f$data; z$tid <- '1610612744'
  testthat::expect_equal(normalize_pbpstats_export(z, f$contract, f$reference)$observations$identity_status, 'roster_disagreement')
})

testthat::test_that('Shot fallback uses unique exact evidence and preserves same-clock ambiguity', {
  folder <- withr::local_tempdir(); f <- pbpstats_test_fixture(folder)
  f$contract$fields$shot <- NULL
  x <- normalize_pbpstats_export(f$data, f$contract, f$reference)
  testthat::expect_equal(x$observations$shot_link_status, 'reconstructed_unique_exact_attributes')
  f$reference$shots <- rbind(f$reference$shots, transform(f$reference$shots, event_id = 'e2'))
  x <- normalize_pbpstats_export(f$data, f$contract, f$reference)
  testthat::expect_equal(x$observations$shot_link_status, 'ambiguous_shot')
  testthat::expect_true(is.na(x$observations$event_id))
  f$data$clock <- '11:00.1'
  testthat::expect_equal(normalize_pbpstats_export(f$data, f$contract, f$reference)$observations$shot_link_status, 'unmatched_shot')
  f$data$clock <- '12:60'
  testthat::expect_equal(normalize_pbpstats_export(f$data, f$contract, f$reference)$observations$shot_link_status, 'insufficient_shot_identity')
  testthat::expect_true(is.na(pbpstats_clock('6:00', 'elapsed_unverified')))
})

testthat::test_that('Duplicate and aggregate source rows cannot inflate matched attempts', {
  folder <- withr::local_tempdir(); f <- pbpstats_test_fixture(folder)
  x <- normalize_pbpstats_export(rbind(f$data, f$data), f$contract, f$reference)
  testthat::expect_true(all(x$observations$identity_status == 'duplicate_native_key'))
  testthat::expect_true(all(is.na(x$observations$event_id)))
  z <- rbind(f$data, f$data); z$event[2] <- 'another-source-row'; f$contract$fields$shot <- NULL
  x <- normalize_pbpstats_export(z, f$contract, f$reference)
  testthat::expect_true(all(x$observations$shot_link_status == 'multiple_source_rows_for_shot'))
  f$contract$observational_unit <- 'player_game_filter'
  x <- normalize_pbpstats_export(f$data, f$contract, f$reference)
  testthat::expect_equal(nrow(x$observations), 1)
  testthat::expect_true(is.na(x$observations$event_id))
  testthat::expect_equal(x$observations$shot_link_status, 'not_applicable')
})

testthat::test_that('Permission evidence, temporary retention and independent rights are enforced', {
  folder <- withr::local_tempdir(); f <- pbpstats_test_fixture(folder)
  p <- f$permission; p$approved <- FALSE
  testthat::expect_error(pbpstats_permission_check(p), 'permission receipt')
  p <- f$permission; p$rights$local_storage <- 'unknown'
  testthat::expect_error(pbpstats_permission_check(p), 'unresolved')
  p <- f$permission; p$rights$retain_after_cancellation <- 'unknown'
  testthat::expect_error(pbpstats_permission_check(p), 'Bounded retention')
  p$retention_until <- format(Sys.time() + 3600, '%Y-%m-%d %H:%M:%S', tz = 'UTC')
  p$membership_ends_at <- format(Sys.time() + 7200, '%Y-%m-%d %H:%M:%S', tz = 'UTC')
  testthat::expect_false(is.na(pbpstats_permission_check(p)$retention_until))
  p$retention_until <- format(Sys.time() - 3600, '%Y-%m-%d %H:%M:%S', tz = 'UTC')
  testthat::expect_error(pbpstats_permission_check(p), 'expired')
  p <- f$permission; p$access_method <- 'undocumented_api'
  testthat::expect_error(pbpstats_permission_check(p), 'No automated')
  p <- f$permission; p$rights$modeling <- 'unknown'
  testthat::expect_false(pbpstats_permission_check(p)$modeling)
  testthat::expect_false(pbpstats_permission_check(f$permission)$derived_publication)
  writeLines('changed synthetic proof', f$permission$evidence_path)
  testthat::expect_error(pbpstats_permission_check(f$permission), 'hash changed')
})

testthat::test_that('Staging is immutable, resumable and blocked from canonical databases', {
  folder <- withr::local_tempdir(); f <- pbpstats_test_fixture(folder)
  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ':memory:'); withr::defer(DBI::dbDisconnect(con, shutdown = TRUE))
  a <- pbpstats_test_stage(con, f, folder)
  before <- DBI::dbReadTable(con, 'pbpstats_tracking_snapshots')
  b <- pbpstats_test_stage(con, f, folder)
  testthat::expect_false(a$reused); testthat::expect_true(b$reused)
  testthat::expect_identical(DBI::dbReadTable(con, 'pbpstats_tracking_snapshots'), before)
  testthat::expect_equal(DBI::dbGetQuery(con, 'SELECT count(*) n FROM pbpstats_tracking_observations')$n, 1)
  testthat::expect_equal(DBI::dbGetQuery(con, 'SELECT count(*) n FROM pbpstats_tracking_research_values')$n, 4)
  testthat::expect_false(any(c('games', 'shot_attempts', 'matchup_observations') %in% DBI::dbListTables(con)))
  changed <- f; changed$contract$observational_unit <- 'player_game_filter'
  testthat::expect_error(pbpstats_test_stage(con, changed, folder), 'cannot be relabeled')
  f$reference$registered_input_fingerprint <- 'changed relevant dependency'
  c <- pbpstats_test_stage(con, f, folder)
  testthat::expect_false(c$reused); testthat::expect_false(c$import_id == a$import_id)
  testthat::expect_equal(DBI::dbGetQuery(con, 'SELECT count(*) n FROM pbpstats_tracking_snapshots')$n, 2)
  testthat::expect_equal(DBI::dbGetQuery(con, 'SELECT count(*) n FROM pbpstats_tracking_active')$n, 1)
  writeLines('corrupted cache', before$raw_path)
  testthat::expect_error(pbpstats_test_stage(con, f, folder), 'hash mismatch')
  other <- DBI::dbConnect(duckdb::duckdb(), dbdir = ':memory:'); withr::defer(DBI::dbDisconnect(other, shutdown = TRUE))
  DBI::dbExecute(other, 'CREATE TABLE games(id VARCHAR)')
  testthat::expect_error(pbpstats_test_stage(other, f, folder), 'canonical warehouse rejected')
  testthat::expect_identical(DBI::dbListTables(other), 'games')
})

testthat::test_that('Conflicting snapshots are excluded and byte-different repeats are not counted twice', {
  folder <- withr::local_tempdir(); f <- pbpstats_test_fixture(folder)
  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ':memory:'); withr::defer(DBI::dbDisconnect(con, shutdown = TRUE))
  pbpstats_test_stage(con, f, folder)
  cat('\n', file = f$path, append = TRUE)
  pbpstats_test_stage(con, f, folder)
  testthat::expect_equal(DBI::dbGetQuery(con, 'SELECT count(*) n FROM pbpstats_tracking_snapshots')$n, 2)
  testthat::expect_equal(DBI::dbGetQuery(con, 'SELECT count(*) n FROM pbpstats_tracking_research_values')$n, 4)
  f$data$touch <- '3.4'; utils::write.csv(f$data, f$path, row.names = FALSE)
  pbpstats_test_stage(con, f, folder)
  testthat::expect_equal(DBI::dbGetQuery(con, 'SELECT count(*) n FROM pbpstats_tracking_observations')$n, 3)
  testthat::expect_equal(DBI::dbGetQuery(con, 'SELECT count(*) n FROM pbpstats_tracking_research_values')$n, 0)
  pbpstats_tracking_reports(con, file.path(folder, 'reports'))
  testthat::expect_equal(nrow(utils::read.csv(file.path(folder, 'reports', 'conflicts.csv'))), 1)
})

testthat::test_that('Research access requires modeling rights and an unexpired retention term', {
  folder <- withr::local_tempdir(); f <- pbpstats_test_fixture(folder)
  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ':memory:'); withr::defer(DBI::dbDisconnect(con, shutdown = TRUE))
  f$permission$rights$modeling <- 'unknown'
  pbpstats_test_stage(con, f, folder)
  testthat::expect_equal(DBI::dbGetQuery(con, 'SELECT count(*) n FROM pbpstats_tracking_research_values')$n, 0)
  testthat::expect_equal(DBI::dbGetQuery(con, 'SELECT count(*) n FROM pbpstats_tracking_observations')$n, 1)
  DBI::dbExecute(con, "UPDATE pbpstats_tracking_snapshots SET retention_until=TIMESTAMP '2000-01-01 00:00:00'")
  testthat::expect_equal(DBI::dbGetQuery(con, 'SELECT count(*) n FROM pbpstats_tracking_current')$n, 0)
  testthat::expect_equal(DBI::dbGetQuery(con, 'SELECT count(*) n FROM pbpstats_tracking_observations')$n, 1)
})

testthat::test_that('Reference contradictions, empty exports and outcome-code ambiguity fail closed', {
  folder <- withr::local_tempdir(); f <- pbpstats_test_fixture(folder)
  ref <- f$reference; ref$games <- rbind(ref$games, transform(ref$games, season = '2022-23'))
  testthat::expect_error(normalize_pbpstats_export(f$data, f$contract, ref), 'Conflicting reference')
  ref <- f$reference; ref$rosters <- rbind(ref$rosters, ref$rosters)
  testthat::expect_error(normalize_pbpstats_export(f$data, f$contract, ref), 'Conflicting reference')
  testthat::expect_error(normalize_pbpstats_export(f$data[FALSE, ], f$contract, f$reference), 'Empty export')
  bad <- f$contract; bad$made_false <- '1'
  testthat::expect_error(pbpstats_contract_check(bad, names(f$data)), 'outcome codes')
  z <- f$data; z$gid <- '9999999999'
  testthat::expect_equal(normalize_pbpstats_export(z, f$contract, f$reference)$observations$identity_status, 'unmatched_identifier')
  testthat::expect_equal(format(pbpstats_utc_time('2030-11-01T23:59:58Z'), '%H:%M:%S', tz = 'UTC'), '23:59:58')
  testthat::expect_true(is.na(pbpstats_utc_time('2030-11-01')))
})

testthat::test_that('Season aggregates and opposing-player context retain their actual unit', {
  folder <- withr::local_tempdir(); f <- pbpstats_test_fixture(folder)
  contract <- f$contract; contract$observational_unit <- 'player_season_filter'; contract$fields$game <- NULL
  x <- normalize_pbpstats_export(f$data, contract, f$reference)
  testthat::expect_true(is.na(x$observations$game_id))
  testthat::expect_true(is.na(x$observations$event_id))
  testthat::expect_equal(x$observations$identity_status, 'mapped')
  z <- f$data; z$season <- '2024'
  testthat::expect_false(normalize_pbpstats_export(z, contract, f$reference)$observations$identity_status == 'mapped')
  contract$season_map <- list(`2024` = '2023-24')
  testthat::expect_equal(normalize_pbpstats_export(z, contract, f$reference)$observations$identity_status, 'mapped')
  contract <- f$contract; contract$fields$opponent_player <- 'pid'; contract$namespaces$opponent_player <- 'nba'
  testthat::expect_equal(normalize_pbpstats_export(f$data, contract, f$reference)$observations$identity_status, 'opponent_roster_disagreement')
})

testthat::test_that('Artifact receipts and provenance cannot silently change during resume', {
  folder <- withr::local_tempdir(); f <- pbpstats_test_fixture(folder)
  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ':memory:'); withr::defer(DBI::dbDisconnect(con, shutdown = TRUE))
  pbpstats_test_stage(con, f, folder)
  prior <- DBI::dbReadTable(con, 'pbpstats_tracking_snapshots')
  changed <- f; changed$permission$rights$derived_publication <- 'confirmed_permitted'
  testthat::expect_error(pbpstats_test_stage(con, changed, folder), 'receipt ID changed')
  bad <- f; bad$contract$export_url <- 'https://tracking.pbpstats.com/export?token=synthetic'
  testthat::expect_error(pbpstats_test_stage(con, bad, folder), 'without credentials')
  bad <- f; bad$contract$exported_at <- 'unknown date'
  testthat::expect_error(pbpstats_test_stage(con, bad, folder), 'Unverified export timestamp')
  writeLines('corrupted receipt', prior$artifact_receipt_path)
  testthat::expect_error(pbpstats_test_stage(con, f, folder), 'receipt hash mismatch')
})

testthat::test_that('A singleton league CSV uses captured scope without invented game/player IDs', {
  folder <- withr::local_tempdir(); f <- pbpstats_test_fixture(folder)
  contract <- f$contract; contract$observational_unit <- 'league_season'
  contract$fields <- list(); contract$key_columns <- character(); contract$namespaces <- list()
  contract$scope_fields <- list(season = '2023-24')
  x <- normalize_pbpstats_export(f$data, contract, f$reference)
  testthat::expect_equal(x$observations$season, '2023-24')
  testthat::expect_equal(x$observations$identity_status, 'not_applicable')
  testthat::expect_true(all(is.na(x$observations[c('game_id','player_id','event_id')])))
  testthat::expect_error(normalize_pbpstats_export(rbind(f$data, f$data), contract, f$reference), 'exactly one')
  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ':memory:'); withr::defer(DBI::dbDisconnect(con, shutdown = TRUE))
  f$contract <- contract; pbpstats_test_stage(con, f, folder)
  testthat::expect_equal(DBI::dbGetQuery(con, 'SELECT count(*) n FROM pbpstats_tracking_research_values')$n, 4)
  testthat::expect_equal(DBI::dbGetQuery(con, 'SELECT count(game_id) n FROM pbpstats_tracking_research_values')$n, 0)
})
