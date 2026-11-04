withr::local_dir(Sys.getenv('WYB_ROOT'))

# Actual inspected header names; all source values and evidence are synthetic.
tracking_defense_fixture <- function() {
  contract <- pbpstats_league_defense_contract('2023-24', 'Regular Season', 'Synthetic test evidence')
  data <- as.data.frame(setNames(as.list(c('10', '8', '70', '2', '3', '0.6667', '100', '0.0300')),
                                 contract$columns), check.names = FALSE)
  list(contract = contract, data = data)
}

testthat::test_that('Inspected Defense schema stays a scoped league aggregate', {
  f <- tracking_defense_fixture()
  testthat::expect_silent(pbpstats_contract_check(f$contract, names(f$data)))
  testthat::expect_identical(f$contract$observational_unit, 'league_season')
  testthat::expect_length(f$contract$fields, 0)
  testthat::expect_length(f$contract$key_columns, 0)
  testthat::expect_identical(f$contract$scope_fields$season_type, 'Regular Season')
  testthat::expect_identical(f$contract$metrics[[6]]$unit, 'fraction')
  testthat::expect_identical(f$contract$metrics[[7]]$unit, 'provider_possessions')
  testthat::expect_identical(f$contract$metrics[[8]]$kind, 'reconstructed')
  testthat::expect_error(pbpstats_league_defense_contract('2024', 'Regular Season', 'evidence'), 'Captured')
  testthat::expect_error(pbpstats_league_defense_contract('2023-24', 'Unknown', 'evidence'), 'Captured')
  testthat::expect_error(pbpstats_league_defense_contract('2023-24', 'Regular Season', ''), 'Captured')
  testthat::expect_error(pbpstats_contract_check(f$contract, rev(names(f$data))), 'Unexpected')
})

testthat::test_that('Aggregate arithmetic respects source display precision and units', {
  f <- tracking_defense_fixture(); checks <- pbpstats_league_defense_checks(f$data)
  testthat::expect_equal(nrow(checks), 9)
  testthat::expect_true(all(checks$passed))
  testthat::expect_false(any(checks$independent))
  testthat::expect_error(pbpstats_league_defense_checks(f$data[FALSE, ]), 'one league')
  testthat::expect_error(pbpstats_league_defense_checks(rbind(f$data, f$data)), 'one league')
  testthat::expect_error(pbpstats_league_defense_checks(f$data[rev(names(f$data))]), 'ordered headers')
  status <- function(data, check) {
    x <- pbpstats_league_defense_checks(data)
    x$status[match(check, x$check)]
  }
  z <- f$data; z[['Def Rim FG%']] <- '0.667'
  testthat::expect_identical(status(z, 'displayed_ratio:Def Rim FG%'), 'passed')
  z[['Def Rim FG%']] <- '0.6666'
  testthat::expect_identical(status(z, 'displayed_ratio:Def Rim FG%'), 'failed_validation')
  z[['Def Rim FG%']] <- '66.67'
  testthat::expect_identical(status(z, 'displayed_ratio:Def Rim FG%'), 'failed_validation')
  z <- f$data; z[['Def Rim FGA Per Poss']] <- '0.0310'
  testthat::expect_identical(status(z, 'displayed_ratio:Def Rim FGA Per Poss'), 'failed_validation')
  z <- f$data; z[['Def Rim FGM']] <- '4'
  testthat::expect_identical(status(z, 'rim_makes_not_above_attempts'), 'failed_validation')
  z <- f$data; z[['Steals']] <- '-1'
  testthat::expect_identical(status(z, 'nonnegative_integer:Steals'), 'failed_validation')
  z[['Steals']] <- '0'
  testthat::expect_identical(status(z, 'nonnegative_integer:Steals'), 'passed')
  z[['Steals']] <- ''
  testthat::expect_identical(status(z, 'nonnegative_integer:Steals'), 'source_missing')
  z <- f$data; z[['Def Rim FGA']] <- ''
  testthat::expect_identical(status(z, 'displayed_ratio:Def Rim FG%'), 'source_missing')
  z <- f$data; z[['Def Rim FGM']] <- z[['Def Rim FGA']] <- z[['Def Rim FG%']] <- '0'
  testthat::expect_identical(status(z, 'displayed_ratio:Def Rim FG%'), 'not_applicable')
  z[['Def Rim FGM']] <- '1'
  testthat::expect_identical(status(z, 'displayed_ratio:Def Rim FG%'), 'failed_validation')
})

testthat::test_that('Scoped retained-use evidence enables private aggregates without automation rights', {
  f <- tracking_defense_fixture(); folder <- withr::local_tempdir()
  path <- file.path(folder, 'synthetic.csv'); utils::write.csv(f$data, path, row.names = FALSE)
  evidence <- file.path(folder, 'synthetic-evidence.txt')
  writeLines('Synthetic report of a scoped provider response. Not a real data grant.', evidence)
  p <- jsonlite::read_json('config/pbpstats_tracking_permission.example.json')
  p$approved <- TRUE; p$receipt_id <- 'SYNTHETIC_SCOPED_REPLY'
  p$evidence_path <- evidence; p$evidence_sha256 <- file_sha256(evidence)
  p$evidence_kind <- 'user_report_of_provider_reply'
  for (name in c('manual_export', 'local_storage', 'retain_after_cancellation', 'modeling', 'derived_publication'))
    p$rights[[name]] <- 'confirmed_permitted'
  p$rights$raw_redistribution <- 'confirmed_prohibited'
  rights <- pbpstats_permission_check(p)
  testthat::expect_true(rights$modeling)
  testthat::expect_true(rights$derived_publication)
  testthat::expect_true(is.na(rights$retention_until))
  testthat::expect_identical(p$rights$automated_download, 'unknown')
  testthat::expect_identical(p$rights$bulk_export, 'unknown')
  bad <- p; bad$access_method <- 'automated_download'
  testthat::expect_error(pbpstats_permission_check(bad), 'No automated')
  ref <- list(games = data.frame(canonical_id = character(), season = character(), game_date = character(),
    home_team_id = character(), away_team_id = character()),
    rosters = data.frame(game_id = character(), player_id = character()),
    shots = data.frame(game_id = character(), event_id = character()))
  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = ':memory:')
  withr::defer(DBI::dbDisconnect(con, shutdown = TRUE))
  stage <- function() stage_pbpstats_export(con, path, f$contract, p, ref,
    cache_dir = file.path(folder, 'private_raw'), artifact_dir = file.path(folder, 'private_artifacts'))
  testthat::expect_false(stage()$reused)
  testthat::expect_true(stage()$reused)
  testthat::expect_equal(nrow(DBI::dbReadTable(con, 'pbpstats_tracking_snapshots')), 1)
  testthat::expect_equal(nrow(DBI::dbReadTable(con, 'pbpstats_tracking_observations')), 1)
  values <- DBI::dbReadTable(con, 'pbpstats_tracking_research_values')
  testthat::expect_equal(nrow(values), 8)
  testthat::expect_equal(sum(values$status == 'reconstructed'), 2)
  testthat::expect_true(all(is.na(values$player_id)))
  testthat::expect_true(all(is.na(values$game_id)))
  testthat::expect_true(all(is.na(values$event_id)))
  testthat::expect_identical(file_sha256(path), file_sha256(file.path(folder, 'private_raw', paste0(file_sha256(path), '.csv'))))
})
