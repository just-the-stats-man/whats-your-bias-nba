withr::local_dir(Sys.getenv('WYB_ROOT'))

testthat::test_that('offline pilot selection preserves gaps, controls and deterministic IDs', {
  z <- expand.grid(i = seq_len(8), group = seq_len(5))
  z$game_id <- as.character(1000 + seq_len(nrow(z)))
  z$season <- c('2006-07', '2003-04', '2015-16', '2021-22', '2023-24')[z$group]
  z$game_date <- as.character(as.Date('2000-01-01') + z$i)
  z$season_type <- ifelse(z$i == 2, 3L, 2L)
  z$pbp_events <- ifelse(z$group == 1, 0L, 400L)
  z$max_period <- ifelse(z$group == 1, NA_integer_, ifelse(z$i == 3, 5L, 4L))
  z$certified_attempts <- ifelse(z$group == 5, 170L, 0L)
  z$noncertified_attempts <- ifelse(z$group == 4, 170L, 0L)
  a <- provider_pilot_cohort(z)
  testthat::expect_identical(a, provider_pilot_cohort(z[nrow(z):1, ]))
  testthat::expect_equal(nrow(a), 20L)
  testthat::expect_equal(length(unique(a$game_id)), 20L)
  testthat::expect_equal(table(a$stratum), table(rep(unique(a$stratum), each = 4)))
  testthat::expect_true(all(is.na(a$max_period[a$stratum == 'missing_pbp'])))
  testthat::expect_equal(max(a$game_date[a$stratum == 'modern_uncertified_shots']), max(z$game_date[z$group == 4]))
  testthat::expect_true(all(vapply(split(a[a$stratum != 'missing_pbp', ], a$stratum[a$stratum != 'missing_pbp']),
                                   function(x) any(x$max_period > 4L) && any(x$season_type == 3L), logical(1))))
  q <- dunkapi_pilot_requests(a)
  testthat::expect_equal(sum(q$maximum_credits), 500)
  testthat::expect_false(any(q$execution_authorized))
  testthat::expect_equal(sum(q$conditional), 20L)
  testthat::expect_true(all(q$endpoint[seq(1, nrow(q), by = 3)] == 'get_game'))
  testthat::expect_true(all(q$offset_rule[q$page == 2 & !is.na(q$page)] == 'actual_next_offset_from_page_1'))
  testthat::expect_error(dunkapi_pilot_requests(rbind(a, a[1, ])), 'Invalid comparison cohort')
  extra <- a[1, ]; extra$game_id <- '999999'
  testthat::expect_error(dunkapi_pilot_requests(rbind(a, extra)), '500-credit')
  testthat::expect_error(provider_pilot_cohort(z[z$group != 1, ]), 'Insufficient')
  z$game_id[1] <- 'nba:1'
  testthat::expect_error(provider_pilot_cohort(z), 'numeric game IDs')
})
