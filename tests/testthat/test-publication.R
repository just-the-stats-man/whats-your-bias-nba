withr::local_dir(Sys.getenv('WYB_ROOT'))

publication_fixture <- function() {
  games <- data.frame(game_id = c('g1','g2','g3','g4','g5'), season = '2024-25',
    season_type = c(2L,2L,2L,5L,3L),
    competition = c('regular_season','regular_season','nba_cup_final','play_in','playoffs'),
    game_date = as.Date('2025-01-01') + 0:4, completed = TRUE,
    home_team_id = c('LAL','DAL','LAL','LAL','DAL'), away_team_id = 'DEN',
    home_score = 10L, away_score = 8L, dataset_id = 'fixture')
  inventory <- games[c('game_id','season','competition','game_date','home_team_id','away_team_id','dataset_id')]
  inventory <- rbind(inventory, transform(inventory[1, ], game_id = 'unadmitted'))
  inventory$has_player_box <- inventory$has_team_box <- inventory$game_id != 'unadmitted'
  inventory$has_pbp <- FALSE
  inventory$validation_status <- ifelse(inventory$has_team_box,'passed','quarantined')
  p <- data.frame(game_id = games$game_id, player_id = 'trade', team_id = games$home_team_id,
    did_not_play = FALSE, minutes = c(12,24,12,12,12), points = c(2,9,2,2,2),
    rebounds = 2L, assists = 1L, turnovers = 0L, fgm = c(1L,3L,1L,1L,1L),
    fga = c(1L,9L,1L,1L,1L), fg3m = c(0L,3L,0L,0L,0L),
    fg3a = c(0L,6L,0L,0L,0L), ftm = 0L, fta = 0L, dataset_id = 'fixture')
  z <- transform(p[1:2, ], player_id = 'bench', did_not_play = c(TRUE,NA),
    minutes = c(NA,0), points = 0L, rebounds = 0L, assists = 0L, turnovers = 0L,
    fgm = 0L, fga = 0L, fg3m = 0L, fg3a = 0L)
  t <- rbind(
    data.frame(game_id = games$game_id, team_id = games$home_team_id, points = 10L, fgm = 5L),
    data.frame(game_id = games$game_id, team_id = games$away_team_id, points = 8L, fgm = 4L))
  t <- transform(t, assists = 1L, turnovers = 1L, total_turnovers = NA_integer_,
                   fga = 10L, fg3m = 0L, fg3a = 0L, ftm = 0L, fta = 0L, dataset_id = 'fixture')
  list(games = games, player_box_scores = rbind(p,z), team_box_scores = t,
    players = data.frame(player_id = c('trade','bench'), name = c('Trade','Bench')),
    team_identities = data.frame(team_id = c('LAL','DAL','DEN'), season = '2024-25',
                                  abbreviation = c('LAL','DAL','DEN'), name = c('LAL','DAL','DEN')),
    schedule_inventory = inventory,
    datasets = data.frame(dataset_id = 'fixture', source_id = 'fixture', revision = 'synthetic',
                           retrieved_at = as.POSIXct('2025-06-01', tz = 'UTC'), sha256 = 'synthetic', url = ''),
    sources = data.frame(source_id = 'fixture', license = 'synthetic', attribution = 'synthetic'))
}

testthat::test_that('Publication preserves stints, competition scopes and weighted denominators', {
  x <- build_publication_tables(publication_fixture())
  regular <- subset(x$player_season, player_id == 'trade' & competition == 'regular_season')
  stints <- subset(x$player_team_season, player_id == 'trade' & competition == 'regular_season')
  testthat::expect_setequal(stints$team_id, c('LAL','DAL'))
  testthat::expect_equal(regular$games_played, sum(stints$games_played))
  testthat::expect_equal(regular$points, 11)
  testthat::expect_equal(regular$points_per_game, 5.5)
  testthat::expect_equal(regular$points_per_36, 11)
  testthat::expect_equal(regular$fg_pct, 4/10)
  testthat::expect_equal(regular$efg_pct, 5.5/10)
  testthat::expect_equal(regular$ts_pct_approx, 11/20)
  testthat::expect_true(is.na(regular$ft_pct))
  testthat::expect_equal(nrow(subset(x$player_career_history, player_id == 'trade')), 4)
  testthat::expect_equal(subset(x$player_career, player_id == 'trade' & competition == 'regular_season')$points, 11)
  testthat::expect_setequal(x$team_season$team_id, c('LAL','DAL','DEN'))
  lal <- subset(x$team_season, team_id == 'LAL' & competition == 'regular_season')
  testthat::expect_equal(c(lal$wins, lal$games, lal$inventory_games), c(1,1,2))
  testthat::expect_true(is.na(lal$total_turnovers))
  testthat::expect_equal(nrow(x$league_season_reference), 2)
  testthat::expect_false(any(x$league_season_reference$workload_eligible))
})

testthat::test_that('Publication preserves missing outcomes and rejects invalid identity and scope', {
  f <- publication_fixture()
  f$player_box_scores$rebounds[1] <- NA
  x <- build_publication_tables(f)
  p <- subset(x$player_season, competition == 'regular_season')
  bench <- subset(p, player_id == 'bench')
  testthat::expect_equal(c(bench$games_played, bench$dnp_rows, bench$unknown_participation_rows), c(0,1,1))
  testthat::expect_true(is.na(bench$points))
  trade <- subset(p, player_id == 'trade')
  testthat::expect_true(is.na(trade$rebounds))
  testthat::expect_equal(trade$rebounds_games_known, 1)
  testthat::expect_equal(trade$turnovers, 0)
  dup <- f
  dup$player_box_scores <- rbind(dup$player_box_scores, dup$player_box_scores[1, ])
  testthat::expect_error(build_publication_tables(dup), 'duplicate key')
  scope <- f
  scope$schedule_inventory$competition[1] <- 'nba_cup_final'
  testthat::expect_error(build_publication_tables(scope), 'disagrees')
  dnp <- f
  dnp$player_box_scores$did_not_play[1] <- TRUE
  testthat::expect_error(build_publication_tables(dnp), 'DNP contradicts')
  score <- f
  score$team_box_scores$points[1] <- 99
  testthat::expect_error(build_publication_tables(score), 'conflicting team')
})

testthat::test_that('Publication input reads frozen Parquet tables with explicit columns', {
  input <- publication_fixture()
  folder <- withr::local_tempdir()
  for (name in names(input)) {
    arrow::write_parquet(transform(input[[name]], extra_private = 'excluded'),
                         file.path(folder, paste0(name, '.parquet')))
  }
  loaded <- read_publication_inputs(folder, 'parquet')
  testthat::expect_false(any(vapply(loaded, function(table) 'extra_private' %in% names(table), logical(1))))
  testthat::expect_equal(nrow(build_publication_tables(loaded)$player_game), 7)
})
