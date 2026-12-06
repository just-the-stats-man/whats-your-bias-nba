withr::local_dir(Sys.getenv('WYB_ROOT'))

product_test_data <- function() {
  g <- data.frame(player_id='p',game_id=c('g1','g2','g3','g4'),
    season=c('2024-25','2024-25','2024-25','2023-24'),competition=c(rep('regular_season',2),'playoffs','regular_season'),
    team_id=c('dal','lal','lal','dal'),game_date=as.Date(c('2024-11-01','2025-03-01','2025-04-26','2024-02-01')),
    participation='played',dataset_id='box',game_dataset_id='game',
    points=c(22,30,45,10),minutes=c(25,35,40,20),rebounds=3,assists=5,turnovers=0,
    fgm=c(8,11,15,4),fga=c(15,20,29,10),fg3m=c(2,3,5,1),fg3a=c(5,8,12,3),ftm=c(4,5,10,1),fta=c(5,6,12,1))
  g <- publication_shooting(g)
  s <- publication_player_summary(g,c('player_id','season','competition'))
  team <- publication_player_summary(g,c('player_id','team_id','season','competition'))
  ref <- transform(s,workload_eligible=TRUE,ts_eligible=TRUE)
  list(player_game=g,player_season=s,player_team_season=team,player_career_history=s,
    league_season_reference=ref,league_coverage=data.frame(season='2024-25',competition='regular_season',
      inventory_games=1230,games_with_player_box=1230),
    players=data.frame(player_id='p',name='Fixture Athlete'),
    collection=list(players=list()), tokens=jsonlite::read_json('config/product_tokens.json'),
    team_identities=data.frame(team_id=c('dal','lal','dal'),season=c('2024-25','2024-25','2023-24'),abbreviation=c('DAL','LAL','DAL')),
    provenance=data.frame(dataset_id=c('box','game'),attribution='Fixture source'),
    manifest=list(schema_version='1.0.0',source_snapshot_utc='2026-10-26T06:49:50Z'),manifest_hash='fixture')
}

testthat::test_that('Cards, tables, and trends use the same selected traded-player grain', {
  data <- product_test_data()
  profile <- function(team) prototype_profile(data,'p','2024-25','regular_season',team)
  dal <- profile('dal')
  lal <- profile('lal')
  total <- profile('all')
  career <- profile('career')
  testthat::expect_equal(c(dal$stats$points,lal$stats$points,total$stats$points,career$stats$points),c(22,30,52,62))
  testthat::expect_identical(total$games$game_id,c('g1','g2'))
  testthat::expect_equal(nrow(lal$stints),3L)
  testthat::expect_equal(lal$label,'LAL')
  testthat::expect_equal(dal$label,'DAL')
  testthat::expect_equal(prototype_game_metric(total$games,'points_per_game'),c(22,30))
  card <- prototype_card(total)
  testthat::expect_equal(card$observed[[1]]$value,26)
  testthat::expect_identical(prototype_stat_table(list(Combined=total))$Combined[1],'26.0')
  testthat::expect_true(all(vapply(card$relative_attributes,function(x)
    identical(x$status,'unavailable') && is.null(x$value),logical(1))))
  testthat::expect_length(card$model_estimates,0)
  testthat::expect_null(card$gameplay$energy_cost)
  testthat::expect_identical(prototype_card(career)$edition_kind,'career')
  testthat::expect_equal(length(prototype_reference(data,'2024-25','regular_season','ts_pct_approx')),1)
  testthat::expect_length(prototype_reference(data,'2024-25','playoffs','ts_pct_approx'),0)
  data$league_coverage$games_with_player_box <- 1229
  testthat::expect_length(prototype_reference(data,'2024-25','regular_season','ts_pct_approx'),0)
})

testthat::test_that('Card export produces a PNG and the HTML exposes unavailable attributes', {
  data <- product_test_data()
  card <- prototype_card(prototype_profile(data,'p','2024-25','regular_season','lal'))
  html <- as.character(prototype_card_view(card))
  testthat::expect_match(html,'Fixture Athlete',fixed=TRUE)
  testthat::expect_match(html,'Unavailable',fixed=TRUE)
  testthat::expect_match(html,'href="#methodology"',fixed=TRUE)
  path <- tempfile(fileext='.png')
  withr::defer(unlink(path))
  draw_prototype_card(card,path)
  testthat::expect_identical(readBin(path,'raw',8),as.raw(c(137,80,78,71,13,10,26,10)))
  testthat::expect_gt(file.info(path)$size,10000)
})
