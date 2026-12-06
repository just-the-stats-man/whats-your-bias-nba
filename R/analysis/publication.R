publication_input_columns <- function() list(
  games = c('game_id', 'season', 'season_type', 'competition', 'game_date', 'completed',
            'home_team_id', 'away_team_id', 'home_score', 'away_score', 'dataset_id'),
  player_box_scores = c('game_id', 'player_id', 'team_id', 'did_not_play', 'minutes',
                        'points', 'rebounds', 'assists', 'turnovers', 'fgm', 'fga',
                        'fg3m', 'fg3a', 'ftm', 'fta', 'dataset_id'),
  team_box_scores = c('game_id', 'team_id', 'points', 'assists', 'turnovers', 'total_turnovers',
                      'fgm', 'fga', 'fg3m', 'fg3a', 'ftm', 'fta', 'dataset_id'),
  players = c('player_id', 'name'),
  team_identities = c('team_id', 'season', 'abbreviation', 'name'),
  schedule_inventory = c('game_id', 'season', 'competition', 'game_date', 'home_team_id',
                         'away_team_id', 'has_player_box', 'has_team_box', 'has_pbp',
                         'validation_status', 'dataset_id'),
  datasets = c('dataset_id', 'source_id', 'revision', 'retrieved_at', 'sha256', 'url'),
  sources = c('source_id', 'license', 'attribution')
)

read_publication_inputs <- function(path, format) {
  columns <- publication_input_columns()
  if (identical(format, 'duckdb')) {
    con <- DBI::dbConnect(duckdb::duckdb(), dbdir = path, read_only = TRUE)
    on.exit(DBI::dbDisconnect(con, shutdown = TRUE))
    read_table <- function(name) DBI::dbGetQuery(con, paste(
      'SELECT', paste(columns[[name]], collapse = ', '), 'FROM', name))
  } else if (identical(format, 'parquet')) {
    read_table <- function(name) arrow::read_parquet(file.path(path, paste0(name, '.parquet')),
                                                    col_select = columns[[name]])
  } else stop('Unsupported publication input format')
  inputs <- setNames(lapply(names(columns), read_table), names(columns))
  for (name in names(inputs)) {
    keys <- switch(name, player_box_scores = c('game_id', 'player_id'),
      team_box_scores = c('game_id', 'team_id'), team_identities = c('team_id', 'season'),
      columns[[name]][1])
    inputs[[name]] <- dplyr::arrange(inputs[[name]], dplyr::across(dplyr::all_of(keys)))
  }
  inputs
}

publication_assert_key <- function(data, keys, label) {
  if (anyNA(data[keys]) || anyDuplicated(data[keys])) stop('Missing or duplicate key in ', label)
}

publication_ratio <- function(numerator, denominator, multiplier = 1) {
  ifelse(!is.na(denominator) & denominator > 0, multiplier * numerator / denominator, NA_real_)
}

publication_shooting <- function(box) {
  dplyr::mutate(box, fg_pct = publication_ratio(fgm, fga),
    fg3_pct = publication_ratio(fg3m, fg3a), ft_pct = publication_ratio(ftm, fta),
    efg_pct = publication_ratio(fgm + 0.5 * fg3m, fga),
    ts_pct_approx = publication_ratio(points, 2 * (fga + 0.44 * fta)))
}

publication_player_counts <- function() {
  c('minutes', 'points', 'rebounds', 'assists', 'turnovers', 'fgm', 'fga', 'fg3m', 'fg3a', 'ftm', 'fta')
}

publication_player_summary <- function(games, keys) {
  counts <- publication_player_counts()
  rates <- setdiff(counts, 'minutes')
  counted <- games$participation == 'played'
  # Keep the group even when its only observations are DNP or unresolved.
  games$counted <- counted
  games <- dplyr::mutate(games, dplyr::across(dplyr::all_of(counts),
    function(value) replace(value, !counted, NA)))
  result <- games |>
    dplyr::group_by(dplyr::across(dplyr::all_of(keys))) |>
    dplyr::summarise(first_box_date = min(game_date), last_box_date = max(game_date),
      box_rows = dplyr::n(), games_played = sum(counted), dnp_rows = sum(participation == 'recorded_dnp'),
      unknown_participation_rows = sum(participation == 'unknown'),
      teams_with_box_rows = dplyr::n_distinct(team_id),
      dplyr::across(dplyr::all_of(counts), function(value) sum(!is.na(value)), .names = '{.col}_games_known'),
      dplyr::across(dplyr::all_of(counts), function(value) {
        if (!any(counted) || anyNA(value[counted])) NA_real_ else sum(as.double(value[counted]))
      }), .groups = 'drop')
  result |>
    dplyr::mutate(dplyr::across(dplyr::all_of(counts), function(value) publication_ratio(value, games_played),
                                .names = '{.col}_per_game'),
                  dplyr::across(dplyr::all_of(rates), function(value) publication_ratio(value, minutes, 36),
                                .names = '{.col}_per_36')) |>
    publication_shooting()
}

publication_team_summary <- function(games) {
  counts <- c('points', 'opponent_points', 'assists', 'turnovers', 'total_turnovers',
              'fgm', 'fga', 'fg3m', 'fg3a', 'ftm', 'fta')
  games |>
    dplyr::group_by(team_id, season, competition) |>
    dplyr::summarise(games = dplyr::n(), first_game = min(game_date), last_game = max(game_date),
      wins = sum(win), losses = sum(!win),
      dplyr::across(dplyr::all_of(counts), function(value) sum(!is.na(value)), .names = '{.col}_games_known'),
      dplyr::across(dplyr::all_of(counts), function(value) if (anyNA(value)) NA_real_ else sum(as.double(value))),
      .groups = 'drop') |>
    dplyr::mutate(win_pct = publication_ratio(wins, games),
      point_differential = points - opponent_points,
      dplyr::across(dplyr::all_of(c('points', 'opponent_points', 'point_differential', 'assists', 'turnovers')),
                    function(value) publication_ratio(value, games), .names = '{.col}_per_game')) |>
    publication_shooting()
}

publication_coverage <- function(inventory, game_ids, team_boxes, player_boxes) {
  sides <- dplyr::bind_rows(
    dplyr::mutate(inventory, team_id = home_team_id),
    dplyr::mutate(inventory, team_id = away_team_id))
  player_keys <- unique(paste(player_boxes$game_id, player_boxes$team_id))
  team_keys <- unique(paste(team_boxes$game_id, team_boxes$team_id))
  sides$admitted <- sides$game_id %in% game_ids
  sides$player_box <- paste(sides$game_id, sides$team_id) %in% player_keys
  sides$team_box <- paste(sides$game_id, sides$team_id) %in% team_keys
  summary <- function(data, keys) data |>
    dplyr::group_by(dplyr::across(dplyr::all_of(keys))) |>
    dplyr::summarise(inventory_games = dplyr::n(), admitted_games = sum(admitted),
      games_with_player_box = sum(player_box), games_with_team_box = sum(team_box),
      inventory_latest_date = max(game_date), .groups = 'drop')
  list(team = summary(sides, c('team_id', 'season', 'competition')),
       league = summary(inventory |>
         dplyr::mutate(admitted = game_id %in% game_ids, player_box = game_id %in% player_boxes$game_id,
                       team_box = game_id %in% team_boxes$game_id), c('season', 'competition')))
}

build_publication_tables <- function(input) {
  columns <- publication_input_columns()
  for (table in names(columns)) require_fields(input[[table]], columns[[table]], table)
  allowed <- c('regular_season', 'playoffs', 'play_in', 'nba_cup_final')
  g <- input$games
  inventory <- input$schedule_inventory
  publication_assert_key(g, 'game_id', 'games')
  publication_assert_key(inventory, 'game_id', 'schedule inventory')
  publication_assert_key(input$players, 'player_id', 'players')
  publication_assert_key(input$team_identities, c('team_id', 'season'), 'team identities')
  publication_assert_key(input$datasets, 'dataset_id', 'datasets')
  publication_assert_key(input$sources, 'source_id', 'sources')
  scope <- c('season', 'game_date', 'home_team_id', 'away_team_id', 'dataset_id')
  if (!nrow(g) || anyNA(g[scope]) || anyNA(inventory[scope]) ||
      any(!g$completed %in% TRUE) || any(g$home_team_id == g$away_team_id))
    stop('Expected dated, completed NBA games with distinct teams')
  codes <- c(regular_season = 2L, playoffs = 3L, play_in = 5L, nba_cup_final = 2L)
  if (any(!g$competition %in% allowed) || any(!inventory$competition %in% allowed) ||
      anyNA(g$season_type) || any(g$season_type != codes[g$competition]))
    stop('Unclassified or conflicting competition')
  i <- match(g$game_id, inventory$game_id)
  compare <- c('season', 'competition', 'game_date', 'home_team_id', 'away_team_id')
  if (anyNA(i) || !all(vapply(compare, function(name)
      all(g[[name]] == inventory[[name]][i], na.rm = FALSE) %in% TRUE, logical(1))))
    stop('Canonical game metadata disagrees with the source inventory')

  game_info <- dplyr::rename(g, game_dataset_id = dataset_id)
  boxes <- function(data, keys, label) {
    publication_assert_key(data, keys, label)
    out <- dplyr::inner_join(data, game_info, by = 'game_id')
    if (nrow(out) != nrow(data) || anyNA(out[c('team_id', 'dataset_id')]) ||
        any(out$team_id != out$home_team_id & out$team_id != out$away_team_id))
      stop('Unmapped game or team in ', label)
    dplyr::mutate(out, is_home = team_id == home_team_id,
      opponent_team_id = ifelse(is_home, away_team_id, home_team_id))
  }
  p <- boxes(input$player_box_scores, c('game_id', 'player_id'), 'player boxes')
  if (any(!p$player_id %in% input$players$player_id)) stop('Unmapped player in player boxes')
  evidence <- Reduce(`|`, lapply(p[publication_player_counts()], function(value) !is.na(value) & value > 0))
  if (any(p$did_not_play %in% TRUE & evidence)) stop('DNP contradicts player participation')
  p$participation <- ifelse(p$did_not_play %in% TRUE, 'recorded_dnp', ifelse(evidence, 'played', 'unknown'))
  p <- p |>
    dplyr::mutate(dplyr::across(dplyr::all_of(publication_player_counts()),
      function(value) replace(value, participation != 'played', NA))) |>
    publication_shooting()
  t <- boxes(input$team_box_scores, c('game_id', 'team_id'), 'team boxes')
  t$opponent_points <- ifelse(t$is_home, t$away_score, t$home_score)
  t$win <- t$points > t$opponent_points
  if (nrow(t) != 2L * nrow(g) || anyNA(t$win) || any(t$points == t$opponent_points) ||
      any(t$points != ifelse(t$is_home, t$home_score, t$away_score))) stop('Incomplete or conflicting team results')
  t <- publication_shooting(t)

  coverage <- publication_coverage(inventory, g$game_id, t, p)
  by_team <- publication_player_summary(p, c('player_id', 'team_id', 'season', 'competition')) |>
    dplyr::left_join(coverage$team, by = c('team_id', 'season', 'competition'))
  by_season <- publication_player_summary(p, c('player_id', 'season', 'competition')) |>
    dplyr::left_join(coverage$league, by = c('season', 'competition'))
  history <- by_season |>
    dplyr::arrange(player_id, competition, season) |>
    dplyr::group_by(player_id, competition) |>
    dplyr::mutate(observed_season_number = dplyr::row_number()) |>
    dplyr::ungroup()
  team_season <- dplyr::left_join(publication_team_summary(t), coverage$team,
                                 by = c('team_id', 'season', 'competition'))
  # The initial descriptive cohort is a proposed product filter. It supplies
  # membership and metric eligibility, with no percentile or ability calculation.
  reference <- by_season |>
    dplyr::filter(competition == 'regular_season') |>
    dplyr::mutate(reference_id = paste('nba', season, 'regular-season', 'workload-v1', sep = ':'),
      workload_eligible = !is.na(minutes) & minutes >= 500 & unknown_participation_rows == 0L,
      fg_eligible = workload_eligible & !is.na(fg_pct) & !is.na(fga) & fga >= 100,
      fg3_eligible = workload_eligible & !is.na(fg3_pct) & !is.na(fg3a) & fg3a >= 50,
      ft_eligible = workload_eligible & !is.na(ft_pct) & !is.na(fta) & fta >= 50,
      efg_eligible = workload_eligible & !is.na(efg_pct) & !is.na(fga) & fga >= 100,
      ts_eligible = workload_eligible & !is.na(ts_pct_approx) & !is.na(fga) & fga >= 100)

  ids <- unique(c(g$dataset_id, p$dataset_id, t$dataset_id, inventory$dataset_id))
  provenance <- input$datasets[input$datasets$dataset_id %in% ids, columns$datasets]
  if (any(!ids %in% provenance$dataset_id) || any(!provenance$source_id %in% input$sources$source_id))
    stop('Missing input provenance')
  provenance <- dplyr::left_join(provenance, input$sources[columns$sources], by = 'source_id')
  list(player_game = p, team_game = t, player_team_season = by_team, player_season = by_season,
       team_season = team_season, player_career_history = history,
       player_career = publication_player_summary(p, c('player_id', 'competition')),
       league_season_reference = reference, team_coverage = coverage$team, league_coverage = coverage$league,
       schedule_coverage = inventory, players = input$players[columns$players],
       team_identities = input$team_identities[columns$team_identities], provenance = provenance)
}
