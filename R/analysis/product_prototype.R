prototype_metrics <- c(points_per_game = 'Points / game', assists_per_game = 'Assists / game',
  rebounds_per_game = 'Rebounds / game', turnovers_per_game = 'Turnovers / game',
  minutes_per_game = 'Minutes / game', points_per_36 = 'Points / 36 min',
  fg_pct = 'FG%', fg3_pct = '3P%', ft_pct = 'FT%', efg_pct = 'eFG%', ts_pct_approx = 'Approx. TS%')
prototype_percent <- c('fg_pct', 'fg3_pct', 'ft_pct', 'efg_pct', 'ts_pct_approx')
prototype_competitions <- c(regular_season = 'Regular season', playoffs = 'Playoffs',
                            play_in = 'Play-in', nba_cup_final = 'NBA Cup final')

prototype_default_path <- function() {
  Sys.getenv('WYB_PUBLICATION', 'data/processed/publication/sprint1-production')
}

load_product_snapshot <- function(path = prototype_default_path()) {
  manifest_file <- file.path(path, 'manifest.json')
  if (!file.exists(manifest_file)) stop('Publication snapshot missing. Set WYB_PUBLICATION or build the historical snapshot.')
  manifest <- jsonlite::read_json(manifest_file)
  if (!identical(manifest$schema_version, '1.0.0')) stop('Prototype requires publication schema 1.0.0')
  tables <- c('player_game','player_team_season','player_season','player_career_history',
    'league_season_reference','league_coverage','team_coverage','players','team_identities','provenance')
  data <- setNames(lapply(tables, function(name) {
    entry <- manifest$tables[[name]]
    if (is.null(entry) || !identical(entry$file, paste0(name,'.parquet'))) stop('Missing snapshot table: ', name)
    file <- file.path(path, entry$file)
    if (!identical(file_sha256(file), entry$sha256)) stop('Snapshot hash mismatch: ', name)
    data <- arrow::read_parquet(file)
    if (nrow(data) != entry$rows || !all(data$snapshot_utc == manifest$source_snapshot_utc))
      stop('Snapshot row count or timestamp mismatch: ', name)
    # The historical product deliberately ends with the validated editorial season.
    if ('season' %in% names(data)) data <- data[data$season <= '2024-25', , drop = FALSE]
    data
  }), tables)
  data$manifest <- manifest
  data$manifest_hash <- file_sha256(manifest_file)
  data$collection <- jsonlite::read_json('config/prototype_collection.json')
  data$tokens <- jsonlite::read_json('config/product_tokens.json')
  data
}

prototype_label <- function(data, id) {
  name <- data$collection$players[[id]]
  if (is.null(name)) name <- data$players$name[match(id, data$players$player_id)]
  name
}

prototype_team <- function(data, team, season) {
  ref <- data$team_identities
  k <- match(paste(team, season), paste(ref$team_id, ref$season))
  ifelse(is.na(k), team, ref$abbreviation[k])
}

prototype_profile <- function(data, id, season, competition, team = 'all') {
  if (length(id) != 1L || length(season) != 1L || length(competition) != 1L || length(team) != 1L)
    stop('Select one player, season, competition and edition')
  career <- identical(team, 'career')
  combined <- identical(team, 'all')
  p <- data$player_game
  scope <- p$player_id == id & p$competition == competition
  if (!career) scope <- scope & p$season == season
  if (!career && !combined) scope <- scope & p$team_id == team
  rows <- p[which(scope), , drop = FALSE]
  if (!nrow(rows)) return(NULL)
  rows <- rows[order(rows$game_date, rows$game_id), , drop = FALSE]
  if (career) {
    stats <- publication_player_summary(rows, c('player_id','competition'))
  } else {
    published <- if (combined) data$player_season else data$player_team_season
    keep <- published$player_id == id & published$season == season & published$competition == competition
    if (!combined) keep <- keep & published$team_id == team
    stats <- published[keep, , drop = FALSE]
  }
  stopifnot(nrow(stats) == 1L)
  stints <- data$player_team_season
  stints <- stints[stints$player_id == id & stints$competition == competition & stints$games_played > 0L, ]
  stints$team <- prototype_team(data, stints$team_id, stints$season)
  stints <- stints[order(stints$first_box_date, stints$team_id), ]
  history <- data$player_career_history
  history <- history[history$player_id == id & history$competition == competition & history$games_played > 0L, ]
  ids <- unique(c(rows$dataset_id, rows$game_dataset_id))
  provenance <- data$provenance[data$provenance$dataset_id %in% ids, , drop = FALSE]
  stopifnot(all(ids %in% provenance$dataset_id))
  list(id = id, name = prototype_label(data, id), season = season, competition = competition, team = team,
       stats = stats, games = rows[rows$participation == 'played', ], stints = stints,
       history = history, source = provenance, manifest = data$manifest, manifest_hash = data$manifest_hash,
       tokens = data$tokens, edition = if (career) 'career' else if (combined) 'season' else 'team_season',
       label = if (career) 'Observed career' else if (combined) 'All teams' else prototype_team(data, team, season))
}

prototype_value <- function(value, key) {
  if (!length(value) || is.na(value)) return('—')
  if (key %in% prototype_percent) return(sprintf('%.1f%%', 100 * value))
  sprintf('%.1f', value)
}

prototype_card <- function(profile) {
  stats <- profile$stats
  keys <- c('points_per_game','assists_per_game','rebounds_per_game','ts_pct_approx')
  edition <- if (profile$edition == 'career' && nrow(profile$history))
    paste(range(profile$history$season), collapse = ' to ') else profile$season
  id <- paste(profile$id, profile$edition, edition, profile$team, profile$competition, sep = ':')
  attributes <- lapply(names(profile$tokens$attributes), function(key)
    list(id = key, icon = profile$tokens$attributes[[key]], status = 'unavailable', value = NULL,
         reason = 'Method pending approval'))
  list(schema_version = '1.0.0', card_id = id, edition_id = id, player_id = profile$id,
       edition_kind = profile$edition, season = if (profile$edition == 'career') NULL else profile$season,
       team_id = if (profile$edition == 'team_season') profile$team else NULL, edition_range = edition,
       competition = profile$competition, name = profile$name, label = profile$label,
       snapshot_utc = profile$manifest$source_snapshot_utc, manifest_hash = profile$manifest_hash,
       publication_schema_version = profile$manifest$schema_version, source_dataset_ids = profile$source$dataset_id,
       attribution = unique(profile$source$attribution),
       coverage = list(games = stats$games_played, minutes = stats$minutes, fga = stats$fga, fta = stats$fta,
                       unknown = stats$unknown_participation_rows),
       observed = lapply(keys, function(key) list(id = key, value = stats[[key]],
         status = if (is.na(stats[[key]])) 'source_missing' else 'derived',
         unit = if (key %in% prototype_percent) 'fraction' else 'per_game',
         denominator = if (key == 'ts_pct_approx') 2 * (stats$fga + .44 * stats$fta) else stats$games_played,
         relation = switch(profile$edition, career = 'player career sum over player_game',
                           season = 'player_season', team_season = 'player_team_season'))),
       relative_attributes = attributes, model_estimates = list(),
       gameplay = list(archetype = 'Pending', signature = 'Pending', strengths = 'Pending', tradeoffs = 'Pending',
                       energy_cost = NULL),
       presentation = list(template = 'court-arc-v1', rarity = switch(profile$edition, team_season = 'Club foil',
         season = 'Season foil', career = 'Archive foil'), art_id = 'abstract-court-v1',
         art_rights = 'Original abstract court illustration. No likeness or team marks.'),
       methodology = 'methodology', tokens = profile$tokens)
}

prototype_reference <- function(data, season, competition, key) {
  # Only the source-audited regular season earns an enabled distribution in v1.
  if (!identical(season, '2024-25') || !identical(competition, 'regular_season')) return(numeric())
  scope <- data$league_coverage
  scope <- scope[which(scope$season == season & scope$competition == competition), ]
  if (nrow(scope) != 1L || scope$inventory_games != 1230L ||
      scope$games_with_player_box != scope$inventory_games) return(numeric())
  r <- data$league_season_reference
  eligibility <- c(fg_pct = 'fg_eligible', fg3_pct = 'fg3_eligible', ft_pct = 'ft_eligible',
                   efg_pct = 'efg_eligible', ts_pct_approx = 'ts_eligible')
  flag <- if (key %in% names(eligibility)) eligibility[[key]] else 'workload_eligible'
  x <- r[[key]][r$season == season & r$competition == competition & r[[flag]] %in% TRUE]
  x[is.finite(x)]
}

prototype_game_metric <- function(rows, key) {
  if (key %in% prototype_percent) return(rows[[key]] * 100)
  if (key == 'points_per_36') return(publication_ratio(rows$points, rows$minutes, 36))
  rows[[sub('_per_game$', '', key)]]
}

prototype_luka_story <- function(data) {
  id <- 'espn:3945274'
  profiles <- lapply(c('espn:6','espn:13','all'), function(team)
    prototype_profile(data, id, '2024-25', 'regular_season', team))
  stopifnot(identical(vapply(profiles, function(x) as.integer(x$stats$games_played), integer(1)), c(22L,28L,50L)),
            nrow(profiles[[3]]$games) == 50L)
  profiles
}
