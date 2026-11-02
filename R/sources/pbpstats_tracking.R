# No HTTP transport: paid membership does not establish API or bulk rights.
# Contracts describe an inspected export; the shipped example is unconfigured.
pbpstats_csv_inspect <- function(path) {
  if (!file.exists(path)) stop('Export file does not exist')
  sha <- file_sha256(path)
  bytes <- readBin(path, 'raw', n = file.info(path)$size)
  text <- iconv(rawToChar(bytes), from = 'UTF-8', to = 'UTF-8', sub = NA_character_)
  if (is.na(text)) stop('Unverified CSV encoding; no partial import')
  bom <- startsWith(text, '\ufeff'); if (bom) text <- substring(text, 2L)
  terminal_newline <- !endsWith(text, '\n'); if (terminal_newline) text <- paste0(text, '\n')
  # DataTables emits valid CSV without a terminal newline. Normalize only the
  # in-memory parser input; the original source bytes and SHA stay unchanged.
  data <- withCallingHandlers(utils::read.csv(text = text, colClasses = 'character', check.names = FALSE,
                          na.strings = character(), fill = FALSE),
                          warning = function(w) stop('CSV parse warning; inspect encoding/quoting before import', call. = FALSE))
  if (!length(names(data)) || any(!nzchar(names(data))) || anyDuplicated(names(data)))
    stop('Empty or duplicate CSV headers; schema review required')
  if (!identical(sha, file_sha256(path))) stop('Export changed during inspection')
  list(data = data, sha256 = sha, columns = names(data),
       rows = nrow(data), parser_bom_removed = bom, parser_terminal_newline_added = terminal_newline,
       empty_cells = vapply(data, function(x) sum(is.na(x) | x == ''), integer(1)))
}

pbpstats_contract_check <- function(contract, columns) {
  units <- c('shot', 'shot_annotation', 'rebound_annotation', 'possession',
             'player_game_filter', 'team_game_filter', 'player_season_filter',
             'team_season_filter', 'matchup_game', 'matchup_season', 'league_season')
  if (!is.list(contract) || !isTRUE(contract$configured) ||
      !isTRUE(contract$source_schema_verified) || !identical(contract$provider, 'pbpstats_tracking') ||
      !is.character(contract$schema_id) || length(contract$schema_id) != 1L || !nzchar(contract$schema_id) ||
      !is.character(contract$schema_evidence) || !nzchar(contract$schema_evidence))
    stop('An inspected, explicitly configured source schema is required')
  if (!contract$observational_unit %in% units ||
      !identical(as.character(unlist(contract$columns)), columns)) stop('Unexpected source schema or observational unit')
  keys <- as.character(unlist(contract$key_columns))
  fields <- unlist(contract$fields, use.names = TRUE)
  league <- identical(contract$observational_unit, 'league_season')
  roles <- c('game', 'player', 'team', 'opponent_player', 'opponent_team', 'season',
             'game_date', 'shot', 'period', 'clock', 'made', 'points_attempted')
  if ((!league && (!length(keys) || !length(fields) || is.null(names(fields)))) ||
      anyDuplicated(keys) || !all(keys %in% columns) || anyDuplicated(names(fields)) ||
      !all(names(fields) %in% roles) || !all(fields %in% columns)) stop('Explicit source keys and field bindings required')
  game_unit <- !grepl('season$', contract$observational_unit) && !grepl('season_filter$', contract$observational_unit)
  if (game_unit && (!'game' %in% names(fields) || !fields[['game']] %in% keys))
    stop('Game-level records require a native game key')
  if (!game_unit && !'season' %in% names(fields) &&
      (is.null(contract$scope_fields$season) || length(contract$scope_fields$season) != 1L))
    stop('Season aggregates require a source field or captured season selector')
  for (role in intersect(names(fields), c('game', 'player', 'team', 'opponent_player', 'opponent_team'))) {
    ns <- contract$namespaces[[role]]
    if (is.null(ns) || !ns %in% c('nba', 'espn')) stop('An explicit reviewed identifier namespace is required')
  }
  if (contract$observational_unit %in% c('shot', 'shot_annotation') &&
      !all(c('player', 'team') %in% names(fields))) stop('Shot rows need player/team identity bindings')
  if ('made' %in% names(fields) && (!length(unlist(contract$made_true)) || !length(unlist(contract$made_false)) ||
      length(intersect(unlist(contract$made_true), unlist(contract$made_false))))) stop('Unambiguous source outcome codes required')
  missing <- as.character(unlist(contract$missing_labels))
  if (any(missing %in% c('0', '0.0'))) stop('Recorded zero cannot be a generic missing label')
  metrics <- contract$metrics
  if (!length(metrics)) stop('No reviewed metric definitions supplied')
  metric_names <- vapply(metrics, function(m) m$metric, character(1))
  if (anyDuplicated(metric_names) || any(!grepl('^[a-z][a-z0-9_]*$', metric_names))) stop('Unique metric names required')
  for (m in metrics) {
    if (!m$column %in% columns || !m$kind %in% c('observed_numeric', 'observed_category', 'provider_estimate', 'reconstructed') ||
        !m$type %in% c('number', 'integer', 'category') || is.null(m$unit) || !nzchar(m$unit) ||
        is.null(m$definition_reference) || !nzchar(m$definition_reference)) stop('Unreviewed metric definition')
    if (identical(m$kind, 'observed_category') && m$type != 'category') stop('Categories cannot be converted to point measurements')
    if (m$type != 'category' && (length(unlist(m$range)) != 2L ||
        any(!is.finite(unlist(m$range))) || m$range[[1]] > m$range[[2]])) stop('Documented numeric range required')
    if (m$type == 'category' && !length(unlist(m$allowed_values))) stop('Documented category labels required')
  }
  invisible(TRUE)
}

pbpstats_utc_time <- function(x) {
  if (is.null(x) || length(x) != 1L || is.na(x) || !nzchar(x)) return(as.POSIXct(NA, tz = 'UTC'))
  format <- if (grepl('^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$', x)) '%Y-%m-%dT%H:%M:%SZ' else
    if (grepl('^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}$', x)) '%Y-%m-%d %H:%M:%S' else NA_character_
  if (is.na(format)) return(as.POSIXct(NA, tz = 'UTC'))
  as.POSIXct(strptime(x, format = format, tz = 'UTC'))
}

pbpstats_permission_check <- function(permission, now = Sys.time()) {
  rights <- c('manual_export', 'local_storage', 'retain_after_cancellation', 'modeling',
              'derived_publication', 'automated_download', 'bulk_export', 'raw_redistribution')
  states <- c('confirmed_permitted', 'confirmed_prohibited', 'unknown')
  if (!is.list(permission) || !identical(permission$provider, 'pbpstats_tracking') ||
      !isTRUE(permission$approved) || is.null(permission$receipt_id) || !nzchar(permission$receipt_id) ||
      !identical(sort(names(permission$rights)), sort(rights)) ||
      any(!unlist(permission$rights) %in% states)) stop('Explicit source-specific permission receipt required')
  if (permission$rights$manual_export != 'confirmed_permitted' ||
      permission$rights$local_storage != 'confirmed_permitted') stop('Manual export and local storage permission remain unresolved')
  if (!identical(permission$access_method, 'official_manual_export')) stop('No automated Tracking transport is implemented or authorized')
  if (is.null(permission$evidence_path) || !file.exists(permission$evidence_path) ||
      is.null(permission$evidence_sha256) || file_sha256(permission$evidence_path) != permission$evidence_sha256)
    stop('Written permission evidence missing or hash changed')
  until <- pbpstats_utc_time(permission$retention_until)
  if (permission$rights$retain_after_cancellation != 'confirmed_permitted') {
    end <- pbpstats_utc_time(permission$membership_ends_at)
    if (is.na(until) || is.na(end) || until > end) stop('Bounded retention within the confirmed membership term required')
  }
  if (!is.na(until) && until <= now) stop('Retention permission expired; ingestion and analytical use blocked')
  if (!is.null(permission$retention_until) && nzchar(permission$retention_until) && is.na(until)) stop('Invalid retention deadline')
  list(retention_until = until, modeling = permission$rights$modeling == 'confirmed_permitted',
       derived_publication = permission$rights$derived_publication == 'confirmed_permitted')
}

pbpstats_native_id <- function(x, namespace, role) {
  x <- as.character(x); x[is.na(x)] <- ''
  x <- sub(paste0('^', namespace, ':'), '', x)
  valid <- grepl('^[0-9]+$', x)
  if (namespace == 'nba' && role == 'game') {
    valid <- valid & nchar(x) <= 10L
    x[valid] <- paste0(vapply(10L - nchar(x[valid]), function(n) paste(rep('0', n), collapse = ''), character(1)), x[valid])
  }
  x[!valid] <- NA_character_; x
}

pbpstats_clock <- function(x, format) {
  if (identical(format, 'seconds_remaining')) {
    good <- grepl('^[0-9]+([.][0-9]+)?$', x)
    out <- suppressWarnings(as.numeric(x)); out[!good] <- NA_real_; return(out)
  }
  if (!identical(format, 'mmss_remaining')) return(rep(NA_real_, length(x)))
  vapply(strsplit(x, ':', fixed = TRUE), function(v) {
    if (length(v) != 2 || !grepl('^[0-9]+$', v[1]) || !grepl('^[0-9]+([.][0-9]+)?$', v[2]) ||
        as.numeric(v[2]) >= 60) return(NA_real_)
    as.numeric(v[1]) * 60 + as.numeric(v[2])
  }, numeric(1))
}

pbpstats_unique_map <- function(ids, reference, namespace, role) {
  native <- pbpstats_native_id(ids, namespace, role)
  ref <- reference[reference$namespace == namespace, , drop = FALSE]
  ref$native_id <- pbpstats_native_id(ref$native_id, namespace, role)
  ref <- unique(ref[c('native_id', 'canonical_id')])
  ref <- ref[!is.na(ref$native_id) & !is.na(ref$canonical_id), , drop = FALSE]
  ambiguous <- unique(ref$native_id[duplicated(ref$native_id) | duplicated(ref$native_id, fromLast = TRUE)])
  reverse <- ref$canonical_id[duplicated(ref$canonical_id) | duplicated(ref$canonical_id, fromLast = TRUE)]
  ambiguous <- unique(c(ambiguous, ref$native_id[ref$canonical_id %in% reverse]))
  j <- match(native, ref$native_id); bad <- is.na(native) | native %in% ambiguous | is.na(j)
  result <- ref$canonical_id[j]; result[bad] <- NA_character_
  list(id = result, status = ifelse(is.na(ids) | ids == '', 'source_missing_identifier',
    ifelse(native %in% ambiguous, 'ambiguous_identifier', ifelse(bad, 'unmatched_identifier', 'mapped'))))
}

normalize_pbpstats_export <- function(data, contract, reference) {
  pbpstats_contract_check(contract, names(data)); n <- nrow(data)
  if (!n) stop('Empty export; preserve the file but do not infer zero observations')
  league <- identical(contract$observational_unit, 'league_season')
  if (league && n != 1L) stop('A league-season aggregate must have exactly one source row')
  game_metadata <- unique(reference$games[c('canonical_id', 'season', 'game_date', 'home_team_id', 'away_team_id')])
  if (anyDuplicated(game_metadata$canonical_id) ||
      anyDuplicated(paste(reference$rosters$game_id, reference$rosters$player_id)) ||
      anyDuplicated(paste(reference$shots$game_id, reference$shots$event_id)))
    stop('Conflicting reference identity/roster/shot keys; no arbitrary selection')
  field <- function(role) {
    x <- if (is.null(contract$fields[[role]])) rep(NA_character_, n) else data[[contract$fields[[role]]]]
    if (role == 'season' && is.null(contract$fields$season) && !is.null(contract$scope_fields$season))
      x <- rep(contract$scope_fields$season, n)
    x[x %in% unlist(contract$missing_labels)] <- NA_character_; x
  }
  raw_json <- vapply(seq_len(n), function(i) as.character(jsonlite::toJSON(as.list(data[i, ]), auto_unbox = TRUE, na = 'null')), character(1))
  keys <- vapply(seq_len(n), function(i) as.character(jsonlite::toJSON(as.list(data[i, unlist(contract$key_columns), drop = FALSE]), auto_unbox = TRUE)), character(1))
  if (league) keys <- rep(as.character(jsonlite::toJSON(list(captured_export_scope = contract$scope_fields), auto_unbox = TRUE)), n)
  obs <- data.frame(source_row = seq_len(n), native_key = keys,
                    game_id = NA_character_, player_id = NA_character_, team_id = NA_character_,
                    opponent_player_id = NA_character_, opponent_team_id = NA_character_,
                    season = field('season'), event_id = NA_character_,
                    identity_status = if (league) 'not_applicable' else 'mapped', shot_link_status = 'not_applicable',
                    raw_record_json = raw_json, stringsAsFactors = FALSE)
  for (role in intersect(c('game', 'player', 'team', 'opponent_player', 'opponent_team'), names(contract$fields))) {
    family <- if (role == 'game') 'games' else if (grepl('player', role)) 'players' else 'teams'
    z <- pbpstats_unique_map(field(role), reference[[family]], contract$namespaces[[role]],
                             if (role == 'game') 'game' else family)
    obs[[paste0(role, '_id')]] <- z$id
    obs$identity_status[z$status != 'mapped'] <- z$status[z$status != 'mapped']
  }
  games <- reference$games[!duplicated(reference$games$canonical_id), , drop = FALSE]
  j <- match(obs$game_id, games$canonical_id)
  if ('game' %in% names(contract$fields)) {
    if ('season' %in% names(contract$fields)) {
      mismatch <- !is.na(j) & !is.na(obs$season) & obs$season != games$season[j]
      obs$identity_status[which(mismatch)] <- 'season_disagreement'
    }
    obs$season <- games$season[j]
    if ('game_date' %in% names(contract$fields)) obs$identity_status[which(!is.na(j) & field('game_date') != games$game_date[j])] <- 'game_date_disagreement'
    for (role in intersect(c('team', 'opponent_team'), names(contract$fields))) {
      id <- obs[[paste0(role, '_id')]]
      good <- id == games$home_team_id[j] | id == games$away_team_id[j]
      obs$identity_status[which(!is.na(id) & !is.na(j) & !good)] <- 'team_not_in_game'
    }
    for (role in intersect(c('player', 'opponent_player'), names(contract$fields))) {
      team_role <- if (role == 'player') 'team' else 'opponent_team'
      roster <- reference$rosters
      roster_keys <- paste(roster$game_id, roster$player_id)
      r <- match(paste(obs$game_id, obs[[paste0(role, '_id')]]), roster_keys)
      bad <- is.na(r) | roster$did_not_play[r] %in% TRUE
      if (team_role %in% names(contract$fields)) bad <- bad | roster$team_id[r] != obs[[paste0(team_role, '_id')]]
      obs$identity_status[which(bad & !is.na(obs[[paste0(role, '_id')]]) & obs$identity_status == 'mapped')] <- 'roster_disagreement'
    }
    if (all(c('player', 'opponent_player') %in% names(contract$fields))) {
      roster <- reference$rosters; key <- paste(roster$game_id, roster$player_id)
      a <- match(paste(obs$game_id, obs$player_id), key); b <- match(paste(obs$game_id, obs$opponent_player_id), key)
      same <- !is.na(a) & !is.na(b) & roster$team_id[a] == roster$team_id[b]
      obs$identity_status[which(same & obs$identity_status == 'mapped')] <- 'opponent_roster_disagreement'
    }
    if (all(c('team', 'opponent_team') %in% names(contract$fields)))
      obs$identity_status[which(obs$team_id == obs$opponent_team_id)] <- 'opponent_team_disagreement'
  }
  missing_key <- if (length(unlist(contract$key_columns))) Reduce(`|`, lapply(data[unlist(contract$key_columns)], function(x) is.na(x) | x %in% unlist(contract$missing_labels))) else rep(FALSE, n)
  obs$identity_status[missing_key] <- 'source_missing_key'
  obs$identity_status[duplicated(keys) | duplicated(keys, fromLast = TRUE)] <- 'duplicate_native_key'
  if (!'game' %in% names(contract$fields)) {
    # Native season labels are not guessed from a year; a reviewed literal map
    # can be supplied when the actual export uses a different convention.
    if (length(contract$season_map)) obs$season <- unname(unlist(contract$season_map)[match(obs$season, names(contract$season_map))])
    valid <- !is.na(obs$season) & grepl('^[0-9]{4}-[0-9]{2}$', obs$season)
    obs$identity_status[!valid] <- 'unverified_season_label'
    if ('player' %in% names(contract$fields)) {
      good <- paste(obs$season, obs$player_id) %in% paste(reference$player_seasons$season, reference$player_seasons$player_id)
      obs$identity_status[!good] <- 'season_roster_unverified'
    }
  }
  if (contract$observational_unit %in% c('shot', 'shot_annotation')) {
    obs$shot_link_status <- 'insufficient_shot_identity'
    shots <- reference$shots
    period <- suppressWarnings(as.numeric(field('period')))
    clock <- pbpstats_clock(field('clock'), contract$clock_format)
    value <- suppressWarnings(as.numeric(field('points_attempted')))
    made <- rep(NA, n); made[field('made') %in% unlist(contract$made_true)] <- TRUE
    made[field('made') %in% unlist(contract$made_false)] <- FALSE
    for (i in which(obs$identity_status == 'mapped')) {
      candidates <- which(shots$game_id == obs$game_id[i] & shots$player_id == obs$player_id[i] & shots$team_id == obs$team_id[i])
      direct <- 'shot' %in% names(contract$fields) && identical(contract$shot_id_namespace, 'canonical_event_id')
      if (direct) {
        candidates <- candidates[shots$event_id[candidates] == field('shot')[i]]
        # Optional source attributes must corroborate an otherwise exact event key.
        for (k in intersect(c('period', 'points_attempted'), names(contract$fields)))
          candidates <- candidates[shots[[k]][candidates] == suppressWarnings(as.numeric(field(k)[i]))]
        if ('clock' %in% names(contract$fields)) candidates <- candidates[shots$clock_seconds[candidates] == clock[i]]
        if ('made' %in% names(contract$fields)) candidates <- candidates[shots$made[candidates] == made[i]]
      } else {
        known <- all(is.finite(c(period[i], clock[i], value[i]))) && !is.na(made[i]) &&
          period[i] >= 1 && period[i] == floor(period[i]) && value[i] %in% c(2, 3) &&
          clock[i] >= 0 && clock[i] <= ifelse(period[i] <= 4, 720, 300)
        if (!known) next
        candidates <- candidates[shots$period[candidates] == period[i] & shots$clock_seconds[candidates] == clock[i] &
                                   shots$points_attempted[candidates] == value[i] & shots$made[candidates] == made[i]]
      }
      candidates <- unique(candidates[!is.na(candidates)])
      obs$shot_link_status[i] <- if (!length(candidates)) 'unmatched_shot' else if (length(candidates) > 1) 'ambiguous_shot' else if (direct) 'verified_event_id' else 'reconstructed_unique_exact_attributes'
      if (length(candidates) == 1L) obs$event_id[i] <- shots$event_id[candidates]
    }
    # Multiple purported shot rows may not independently become one attempt.
    linked <- which(!is.na(obs$event_id)); pair <- paste(obs$game_id[linked], obs$event_id[linked])
    dup <- duplicated(pair) | duplicated(pair, fromLast = TRUE)
    obs$shot_link_status[linked[dup]] <- 'multiple_source_rows_for_shot'; obs$event_id[linked[dup]] <- NA_character_
  }
  vals <- lapply(contract$metrics, function(m) {
    raw <- data[[m$column]]; missing <- is.na(raw) | raw %in% unlist(contract$missing_labels)
    number <- rep(NA_real_, n); valid <- rep(FALSE, n)
    if (m$type == 'category') valid <- raw %in% unlist(m$allowed_values) else {
      syntax <- grepl('^[+-]?([0-9]+([.][0-9]*)?|[.][0-9]+)([eE][+-]?[0-9]+)?$', raw)
      number <- suppressWarnings(as.numeric(raw)); valid <- syntax & is.finite(number) & number >= m$range[[1]] & number <= m$range[[2]]
      if (m$type == 'integer') valid <- valid & number == floor(number)
    }
    valid[is.na(valid)] <- FALSE
    status <- ifelse(missing, 'source_missing', ifelse(valid,
      if (m$kind == 'provider_estimate') 'estimated' else if (m$kind == 'reconstructed') 'reconstructed' else 'observed', 'failed_validation'))
    data.frame(source_row = seq_len(n), metric = m$metric, raw_value = raw,
                numeric_value = ifelse(!missing & valid, number, NA_real_),
                category_value = if (m$type == 'category') ifelse(!missing & valid, raw, NA_character_) else NA_character_,
                unit = m$unit, epistemic_kind = m$kind, status = status, stringsAsFactors = FALSE)
  })
  obs$observation_key <- vapply(keys, function(k) digest::digest(list(contract$schema_id, contract$observational_unit, contract$export_filters, k), algo = 'sha256'), character(1))
  obs$value_hash <- vapply(raw_json, digest::digest, character(1), algo = 'sha256')
  list(observations = obs, values = do.call(rbind, vals))
}
