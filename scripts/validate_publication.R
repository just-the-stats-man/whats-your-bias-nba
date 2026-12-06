# Validate the Sprint 1 historical focus cohort against frozen source evidence.
source('scripts/load.R')
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2L) stop('Usage: Rscript scripts/validate_publication.R PUBLICATION_DIR WAREHOUSE_PARQUET_DIR')
manifest <- jsonlite::read_json(file.path(args[1], 'manifest.json'))
stopifnot(identical(manifest$schema_version, '1.0.0'), identical(manifest$current_season_presentation, FALSE))
read_publication <- function(table) {
  record <- manifest$tables[[table]]
  path <- file.path(args[1], record$file)
  stopifnot(identical(file_sha256(path), record$sha256))
  result <- arrow::read_parquet(path)
  stopifnot(nrow(result) == record$rows, all(result$snapshot_utc == manifest$source_snapshot_utc))
  result
}
regular <- function(data) subset(data, season == '2024-25' & competition == 'regular_season')
player_season <- regular(read_publication('player_season'))
stints <- regular(read_publication('player_team_season'))
games <- regular(read_publication('player_game'))
teams <- regular(read_publication('team_season'))
team_games <- regular(read_publication('team_game'))
refs <- regular(read_publication('league_season_reference'))
stopifnot(nrow(teams) == 30L, sum(teams$games) == 2460L, nrow(refs) == nrow(player_season),
          !anyDuplicated(refs$player_id), sum(refs$workload_eligible) > 0)

ids <- c(luka = 'espn:3945274', davis = 'espn:6583', lebron = 'espn:1966',
         reaves = 'espn:4066457', jokic = 'espn:3112335')
expect_stints <- list(luka = c('espn:13'=28,'espn:6'=22), davis = c('espn:13'=42,'espn:6'=9),
                      lebron = c('espn:13'=70), reaves = c('espn:13'=73), jokic = c('espn:7'=70))
for (name in names(ids)) {
  player <- ids[[name]]
  combined <- subset(player_season, player_id == player)
  team <- subset(stints, player_id == player & games_played > 0L)
  observed <- subset(games, player_id == player & participation == 'played')
  expected <- expect_stints[[name]]
  stopifnot(setequal(team$team_id, names(expected)),
            all(team$games_played[match(names(expected), team$team_id)] == expected),
            combined$games_played == sum(team$games_played), combined$games_played == nrow(observed),
            combined$points == sum(observed$points), combined$fga == sum(observed$fga),
            isTRUE(all.equal(combined$efg_pct, (sum(observed$fgm) + 0.5 * sum(observed$fg3m)) / sum(observed$fga))))
}
lal <- subset(teams, team_id == 'espn:13')
den <- subset(teams, team_id == 'espn:7')
stopifnot(lal$games == 82L, den$games == 82L, lal$inventory_games == 82L, den$inventory_games == 82L,
          lal$wins == 50L, den$wins == 50L)

# Published values are compared with registered saved cross-source checks.
# These checks classify source independence, not independent observation of play.
source <- arrow::read_parquet(file.path(args[2], 'reconciliation_checks.parquet'))
metrics <- c('points','fgm','fga','fg3m','fg3a','ftm','fta','assists','turnovers')
controls <- subset(team_games, team_id %in% c('espn:13','espn:7'))
controls <- controls[order(controls$game_date, controls$game_id), ]
control_keys <- paste(controls$game_id, controls$team_id)
source <- subset(source, independent %in% TRUE & metric %in% metrics)
checked <- split(source, paste(source$game_id, source$team_id))
selected <- vapply(c('espn:13','espn:7'), function(team) {
  candidates <- control_keys[controls$team_id == team]
  sound <- vapply(checked[candidates], function(x)
    length(x$metric) == length(metrics) && setequal(x$metric, metrics) && all(x$passed %in% TRUE),
    logical(1))
  if (!any(sound)) stop('No complete agreeing reference for ', team)
  candidates[which(sound)[1]]
}, character(1))
for (key in selected) {
  row <- controls[match(key, control_keys), ]
  checks <- checked[[key]]
  expected <- as.numeric(unlist(row[checks$metric], use.names = FALSE))
  stopifnot(all(expected == checks$warehouse_value), all(expected == checks$reference_value))
}
cat('Validated five player histories, 30 teams,', nrow(refs), 'reference rows and',
    length(selected) * length(metrics), 'source comparisons.\n')
