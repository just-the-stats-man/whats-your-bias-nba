# Offline, purposive comparison sample. These functions never request data.
provider_pilot_cohort <- function(games, per_stratum = 4L) {
  required <- c('game_id', 'season', 'game_date', 'season_type', 'pbp_events',
                'max_period', 'certified_attempts', 'noncertified_attempts')
  if (!all(required %in% names(games)) || anyNA(games$game_id) ||
      anyDuplicated(games$game_id) ||
      any(!grepl('^[0-9]+$', games$game_id))) stop('Unique canonical numeric game IDs required')
  if (length(per_stratum) != 1L || is.na(per_stratum) || per_stratum < 1L ||
      per_stratum != as.integer(per_stratum)) stop('Invalid stratum size')
  year <- suppressWarnings(as.integer(substr(games$season, 1, 4)))
  eligible <- !is.na(year) & year >= 2003L
  modern <- eligible & year %in% 2021:2023
  strata <- list(
    missing_pbp = eligible & games$pbp_events == 0,
    early_2003_existing_pbp = eligible & games$season == '2003-04' & games$pbp_events > 0,
    mid_2015_existing_pbp = eligible & games$season == '2015-16' & games$pbp_events > 0,
    modern_uncertified_shots = modern & games$pbp_events > 0 & games$noncertified_attempts > 0,
    modern_certified_controls = modern & games$pbp_events > 0 & games$certified_attempts > 0 &
      games$noncertified_attempts == 0)
  selected <- character(); out <- list()
  for (name in names(strata)) {
    z <- games[which(strata[[name]] & !games$game_id %in% selected), , drop = FALSE]
    z <- z[order(z$game_date, z$game_id), , drop = FALSE]
    if (nrow(z) < per_stratum) stop(paste('Insufficient observed games for', name))
    # Include regular season, postseason and observed OT when available, then
    # spread the remaining choices across dates. Missing PBP implies unknown OT.
    anchors <- unique(c(which(z$season_type == 2L)[1], which(z$season_type == 3L)[1],
                        which(z$max_period > 4L)[1]))
    pick <- head(anchors[!is.na(anchors)], per_stratum)
    left <- setdiff(seq_len(nrow(z)), pick)
    needed <- per_stratum - length(pick)
    if (needed > 0L) {
      spread <- if (needed == 1L) length(left) else unique(round(seq(1, length(left), length.out = needed)))
      pick <- c(pick, left[spread])
    }
    z <- z[sort(pick), , drop = FALSE]; z$stratum <- name
    out[[name]] <- z; selected <- c(selected, z$game_id)
  }
  result <- do.call(rbind, out); rownames(result) <- NULL
  result
}

dunkapi_pilot_requests <- function(cohort) {
  if (!nrow(cohort) || !all(c('game_id', 'stratum') %in% names(cohort)) ||
      anyNA(cohort$game_id) || anyDuplicated(cohort$game_id) ||
      any(!grepl('^[0-9]+$', cohort$game_id))) stop('Invalid comparison cohort')
  # Page two is conditional on the actual next_offset, never a guessed 1000.
  out <- do.call(rbind, lapply(seq_len(nrow(cohort)), function(i) data.frame(
    game_id = cohort$game_id[i], stratum = cohort$stratum[i],
    endpoint = c('get_game', 'get_plays', 'get_plays'),
    page = c(NA_integer_, 1L, 2L),
    offset_rule = c('not_applicable', '0', 'actual_next_offset_from_page_1'),
    conditional = c(FALSE, FALSE, TRUE),
    maximum_credits = c(dunkapi_cost('get_game'), dunkapi_cost('get_plays'), dunkapi_cost('get_plays')),
    execution_authorized = FALSE, stringsAsFactors = FALSE)))
  if (sum(out$maximum_credits) > 500L) stop('Plan exceeds the 500-credit free pilot ceiling')
  rownames(out) <- NULL; out
}
