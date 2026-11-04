# This is the inspected eight-column league Defense table CSV, not the
# uninspected shooting/season export schema. Never expand it into events.
pbpstats_league_defense_contract <- function(season, season_type, schema_evidence) {
  if (length(season) != 1L || is.na(season) || !grepl('^[0-9]{4}-[0-9]{2}$', season) ||
      length(season_type) != 1L || is.na(season_type) ||
      !season_type %in% c('Regular Season', 'Playoffs', 'Play In') ||
      length(schema_evidence) != 1L || is.na(schema_evidence) || !nzchar(schema_evidence))
    stop('Captured season/type and actual schema evidence required')
  columns <- c('Steals', 'Blocks', 'DReb', 'Def Rim FGM', 'Def Rim FGA',
               'Def Rim FG%', 'Possessions', 'Def Rim FGA Per Poss')
  metrics <- c('steals', 'blocks', 'defensive_rebounds', 'def_rim_fgm', 'def_rim_fga',
               'def_rim_fg_fraction', 'provider_possessions', 'def_rim_fga_per_provider_possession')
  ratios <- c(6L, 8L)
  list(provider = 'pbpstats_tracking', configured = TRUE, source_schema_verified = TRUE,
    schema_id = 'tracking-league-defense-table-v1', schema_evidence = schema_evidence,
    observational_unit = 'league_season', columns = columns, key_columns = character(),
    fields = list(), namespaces = list(), missing_labels = '',
    scope_fields = list(season = season, season_type = season_type, measure = 'Defense', output = 'League'),
    export_url = 'https://tracking.pbpstats.com/stats-nba-tracking-totals',
    export_filters = list(season_label = season, season_type_label = season_type,
                         stat_measure_label = 'Defense', output_label = 'League'),
    metrics = lapply(seq_along(columns), function(i) list(metric = metrics[i], column = columns[i],
      kind = if (i %in% ratios) 'reconstructed' else 'observed_numeric',
      type = if (i %in% ratios) 'number' else 'integer',
      unit = if (i == 6L) 'fraction' else if (i == 8L) 'attempts_per_provider_possession' else
        if (i == 7L) 'provider_possessions' else 'count',
      # Integer bound is exact numeric representation, not a basketball limit.
      range = c(0, if (i == 6L) 1 else 2^53 - 1),
      definition_reference = paste('Official league Defense CSV header:', columns[i],
        '; displayed ratios checked against exported totals; possession/rim definitions not independently established'))))
}

pbpstats_league_defense_checks <- function(data) {
  columns <- pbpstats_league_defense_contract('2023-24', 'Regular Season', 'header inventory')$columns
  if (!identical(names(data), columns) || nrow(data) != 1L)
    stop('Expected one league Defense aggregate with the inspected ordered headers')
  value <- function(name) as.character(data[[name]][1])
  number <- function(name) suppressWarnings(as.numeric(value(name)))
  numeric_syntax <- function(s) !is.na(s) && grepl('^[0-9]+([.][0-9]+)?$', s)
  counts <- columns[c(1:5, 7)]
  missing <- function(names) any(vapply(names, function(n) is.na(value(n)) || !nzchar(value(n)), logical(1)))
  count_valid <- function(names) all(vapply(names, function(n) numeric_syntax(value(n)) &&
    is.finite(number(n)) && number(n) <= 2^53 - 1 && number(n) == floor(number(n)), logical(1)))
  checks <- list()
  add <- function(name, status) {
    checks[[length(checks) + 1L]] <<- data.frame(check = name, status = status,
      passed = if (status == 'passed') TRUE else if (status == 'failed_validation') FALSE else NA,
      independent = FALSE)
  }
  for (name in counts) add(paste0('nonnegative_integer:', name),
    if (missing(name)) 'source_missing' else if (count_valid(name)) 'passed' else 'failed_validation')
  names <- c('Def Rim FGM', 'Def Rim FGA')
  add('rim_makes_not_above_attempts', if (missing(names)) 'source_missing' else
    if (count_valid(names) && number(names[1]) <= number(names[2])) 'passed' else 'failed_validation')
  for (spec in list(c('Def Rim FG%', 'Def Rim FGM', 'Def Rim FGA'),
                    c('Def Rim FGA Per Poss', 'Def Rim FGA', 'Possessions'))) {
    status <- 'failed_validation'
    if (missing(spec)) status <- 'source_missing' else if (count_valid(spec[2:3]) && numeric_syntax(value(spec[1]))) {
      if (number(spec[3]) == 0) {
        # 0/0 has no observed ratio; never certify a recorded zero as its value.
        status <- if (number(spec[2]) == 0) 'not_applicable' else 'failed_validation'
      } else {
        s <- value(spec[1])
        digits <- if (grepl('.', s, fixed = TRUE)) nchar(sub('^[^.]*[.]', '', s)) else 0L
        expected <- number(spec[2]) / number(spec[3])
        tolerance <- 0.5 * 10^(-digits) + 8 * .Machine$double.eps * max(1, abs(expected))
        in_range <- is.finite(number(spec[1])) && (spec[1] != 'Def Rim FG%' || number(spec[1]) <= 1)
        if (in_range && abs(number(spec[1]) - expected) <= tolerance) status <- 'passed'
      }
    }
    add(paste0('displayed_ratio:', spec[1]), status)
  }
  do.call(rbind, checks)
}
