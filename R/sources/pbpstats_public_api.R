# Public api.pbpstats.com only. No Patreon/Tracking authentication or transport.
pbpstats_api_request <- function(endpoint, params, contract = jsonlite::read_json('config/pbpstats_public_api_interface.json')) {
  op <- contract$operations[[endpoint]]
  if (is.null(op) || !is.list(params) || is.null(names(params)) || anyDuplicated(names(params)) ||
      any(!names(params) %in% names(op$parameters))) stop('Unsupported public API endpoint or parameters')
  for (name in names(op$parameters)) {
    p <- op$parameters[[name]]; value <- params[[name]]
    if (is.null(value)) { if (isTRUE(p$required)) stop('Required API parameter missing'); next }
    if (length(value) != 1L || is.na(value)) stop('API parameters must be known scalars')
    good <- switch(p$type, string = is.character(value), integer = is.numeric(value) && is.finite(value) && value == floor(value),
                   boolean = is.logical(value), FALSE)
    if (!good || (length(p$enum) && !value %in% unlist(p$enum))) stop('Invalid API parameter type or enum')
    if (identical(p$type, 'integer')) params[[name]] <- as.integer(value)
  }
  if (endpoint == 'game_stats' && !grepl('^00[0-9]{8}$', params$GameId)) stop('An explicit native ten-digit NBA game ID is required')
  if (endpoint == 'possessions') {
    if (!grepl('^[0-9]{4}-[0-9]{2}$', params$Season) || grepl(',', params$Season) ||
        as.integer(substr(params$Season, 6, 7)) != (as.integer(substr(params$Season, 1, 4)) + 1L) %% 100L ||
        !grepl('^161061[0-9]{4}$', params$TeamId)) stop('A single NBA season and team are required')
    if (is.null(params$FromDate) || is.null(params$ToDate) || !identical(params$FromDate, params$ToDate))
      stop('The bounded possession client requires one explicit date')
    date <- tryCatch(as.Date(params$FromDate, format = '%Y-%m-%d'), error = function(e) NA)
    if (is.na(date) || format(date, '%Y-%m-%d') != params$FromDate) stop('Invalid game date')
  }
  params <- params[order(names(params))]
  list(endpoint = endpoint, path = op$path, params = params,
       request_hash = digest::digest(list(op$path, params, contract), algo = 'sha256'))
}

pbpstats_api_lineup <- function(id) {
  if (!is.character(id) || length(id) != 1L || is.na(id)) return(NULL)
  players <- strsplit(id, '-', fixed = TRUE)[[1]]
  if (length(players) != 5L || anyDuplicated(players) || any(!grepl('^[1-9][0-9]*$', players)) ||
      !identical(players, sort(players, method = 'radix'))) return(NULL)
  players
}

pbpstats_api_validate <- function(payload, request, allowed_games) {
  # Explicit semantic subset guards, not a claim of validating all 98 schemas.
  if (!is.list(payload) || is.null(names(payload))) stop('Unsupported public API response envelope')
  if (request$endpoint == 'game_stats') {
    needed <- c('stats','team_results','home_team_id','away_team_id','date','league','season','season_type')
    if (!all(needed %in% names(payload)) || !identical(payload$league, 'nba') ||
        !all(vapply(payload[c('home_team_id','away_team_id','date','season','season_type')],
          function(x) is.character(x) && length(x) == 1L && !is.na(x) && nzchar(x), logical(1))))
      stop('Incomplete game-stat identity/schema; not an observed zero')
    for (side in c('Home','Away')) {
      rows <- payload$stats[[side]]$FullGame; team <- payload$team_results[[side]]$FullGame
      if (!is.list(rows) || !is.list(team) || is.null(names(team))) stop('Unsupported game-stat period envelope')
      for (row in rows) {
        if (!is.list(row) || is.null(row$EntityId) || length(row$EntityId) != 1L || !is.character(row$EntityId)) stop('Missing entity identity')
        if (request$params$Type == 'Lineup' && is.null(pbpstats_api_lineup(row$EntityId))) stop('Invalid five-player lineup identity')
        for (k in intersect(c('SecondsPlayed','FG2A','FG2M','FG3A','FG3M','Points','OffPoss','DefPoss'), names(row))) {
          v <- row[[k]]
          if (!is.null(v) && (length(v) != 1L || !is.numeric(v) || !is.finite(v) || v < 0 ||
              (k != 'SecondsPlayed' && v != floor(v)))) stop('Invalid game-stat measurement')
        }
        for (pair in list(c('FG2M','FG2A'),c('FG3M','FG3A'))) if (!is.null(row[[pair[1]]]) && !is.null(row[[pair[2]]]) && row[[pair[1]]] > row[[pair[2]]]) stop('Game-stat shooting identity failed')
      }
    }
    return(list(validation = 'pinned_interface_subset', completeness = 'single_game_aggregate_not_stint_sequence',
                returned_records = sum(vapply(c('Home','Away'), function(k) length(payload$stats[[k]]$FullGame), integer(1)))))
  }
  if (!all(c('possessions','player_results','team_results') %in% names(payload)) ||
      !is.list(payload$possessions) || !is.list(payload$player_results) || !is.list(payload$team_results)) stop('Unsupported possession response schema')
  required <- c('GameId','GameDate','Period','StartTime','EndTime','Events','StartType','FG2A','FG2M','FG3A','FG3M','Turnovers','OffensiveRebounds')
  for (p in payload$possessions) {
    if (!is.list(p) || !all(required %in% names(p)) || !p$GameId %in% allowed_games) stop('Possession response is malformed or outside the approved game scope')
    for (k in c('Period','FG2A','FG2M','FG3A','FG3M','Turnovers','OffensiveRebounds')) {
      v <- p[[k]]
      if (length(v) != 1L || !is.numeric(v) || !is.finite(v) || v != floor(v) || v < 0 || (k == 'Period' && v < 1)) stop('Invalid possession counts/period')
    }
    if (p$FG2M > p$FG2A || p$FG3M > p$FG3A) stop('Possession shooting identity failed')
  }
  n <- length(payload$possessions)
  list(validation = 'pinned_interface_subset', returned_records = n,
       completeness = if (!n) 'empty_query_unresolved' else if (n >= 500L) 'cap_boundary_or_truncated' else 'below_cap_not_proof_of_complete_game')
}

pbpstats_api_transport <- function(url, params, max_bytes) {
  req <- httr2::request(url) |> httr2::req_url_query(!!!params) |>
    httr2::req_headers(Accept = 'application/json') |> httr2::req_user_agent('whats-your-bias-nba public-api small diagnostic') |>
    httr2::req_timeout(20) |> httr2::req_options(followlocation = FALSE, maxfilesize = max_bytes) |>
    httr2::req_error(is_error = function(resp) FALSE)
  response <- httr2::req_perform(req)
  list(status = httr2::resp_status(response), body = httr2::resp_body_raw(response),
       retry_after = httr2::resp_header(response, 'retry-after'),
       etag = httr2::resp_header(response, 'etag'), last_modified = httr2::resp_header(response, 'last-modified'))
}

pbpstats_public_api_client <- function(plan = NULL, control_dir = 'data/processed/pbpstats_public_api/control',
                                      cache_dir = 'data/raw/authorized/pbpstats_public_api',
                                      transport = pbpstats_api_transport, now = Sys.time, wait = Sys.sleep) {
  structure(list(plan = plan, control_dir = control_dir, cache_dir = cache_dir, transport = transport,
    now = now, wait = wait, memory = new.env(parent = emptyenv()),
    contract = jsonlite::read_json('config/pbpstats_public_api_interface.json')), class = 'pbpstats_public_api_client')
}

pbpstats_public_api_get <- function(client, endpoint, params) {
  plan <- client$plan
  if (!is.list(plan) || !isTRUE(plan$enabled) || !identical(plan$provider, 'pbpstats_public_api') ||
      !identical(plan$access_basis, 'documented_small_public_GET') ||
      length(plan$plan_id) != 1L || !nzchar(plan$plan_id) ||
      length(plan$max_requests) != 1L || !is.numeric(plan$max_requests) || !is.finite(plan$max_requests) ||
      plan$max_requests < 1 || plan$max_requests > 10 || plan$max_requests != floor(plan$max_requests) ||
      length(plan$min_interval_seconds) != 1L || !is.finite(plan$min_interval_seconds) || plan$min_interval_seconds < 5 ||
      length(plan$max_response_bytes) != 1L || !is.finite(plan$max_response_bytes) ||
      plan$max_response_bytes < 1 || plan$max_response_bytes > 5e6 || !length(plan$requests))
    stop('An explicit bounded public-read plan is required; no request sent')
  expiry <- suppressWarnings(as.POSIXct(strptime(plan$expires_at, '%Y-%m-%dT%H:%M:%SZ', tz = 'UTC')))
  if (length(expiry) != 1L || is.na(expiry) || expiry <= client$now()) stop('Public-read plan expired; no request sent')
  request <- pbpstats_api_request(endpoint, params, client$contract)
  allowed <- lapply(plan$requests, function(x) pbpstats_api_request(x$endpoint, x$params, client$contract))
  if (!request$request_hash %in% vapply(allowed, `[[`, character(1), 'request_hash')) stop('Request outside the exact approved scope')
  games <- unlist(plan$game_ids)
  if (!length(games) || any(!grepl('^00[0-9]{8}$', games)) ||
      (endpoint == 'game_stats' && !params$GameId %in% games)) stop('Native game scope missing or inconsistent')
  disk <- isTRUE(plan$persistent_cache)
  if (disk) {
    grant <- plan$cache_permission
    until <- suppressWarnings(as.POSIXct(strptime(grant$expires_at, '%Y-%m-%dT%H:%M:%SZ', tz = 'UTC')))
    if (!isTRUE(grant$local_retention) || length(until) != 1L || is.na(until) || until <= client$now() ||
        is.null(grant$evidence_path) || !file.exists(grant$evidence_path) ||
        !identical(file_sha256(grant$evidence_path), grant$evidence_sha256)) stop('Written unexpired retention evidence required for persistent caching')
  }
  dir.create(client$control_dir, recursive = TRUE, showWarnings = FALSE)
  control <- normalizePath(client$control_dir, winslash = '/')
  lock <- file.path(control, 'request.lock')
  if (!dir.create(lock, showWarnings = FALSE)) stop('Another public API request is active')
  stopifnot(dirname(normalizePath(lock, winslash = '/')) == control)
  on.exit(unlink(lock, recursive = TRUE), add = TRUE)
  state_path <- file.path(control, 'request_state.rds')
  state <- if (file.exists(state_path)) readRDS(state_path) else list(plans = list(), next_allowed = as.POSIXct(NA, tz = 'UTC'), cache = list())
  plan_hash <- digest::digest(plan, algo = 'sha256'); id <- digest::digest(plan$plan_id, algo = 'sha256')
  account <- state$plans[[id]]
  if (is.null(account)) account <- list(hash = plan_hash, attempts = 0L)
  if (!identical(account$hash, plan_hash)) stop('Plan ID changed; preserve the old plan and use a separately reviewed ID')
  cache_key <- request$request_hash
  cached <- client$memory[[cache_key]]
  if (is.null(cached) && disk && !is.null(state$cache[[cache_key]])) {
    pointer <- state$cache[[cache_key]]
    if (file_sha256(pointer$receipt_path) != pointer$receipt_sha256) stop('Cache receipt hash mismatch')
    receipt <- readRDS(pointer$receipt_path)
    if (file_sha256(receipt$raw_path) != receipt$sha256) stop('Cached response hash mismatch')
    cached <- list(bytes = readBin(receipt$raw_path, 'raw', n = file.info(receipt$raw_path)$size), receipt = receipt)
  }
  age <- if (is.null(cached)) Inf else as.numeric(difftime(client$now(), cached$receipt$received_at, units = 'secs'))
  if (is.finite(age) && age < 0) stop('Cache timestamp is in the future')
  if (!is.null(cached) && age <= 3600) {
    if (digest::digest(cached$bytes, algo = 'sha256', serialize = FALSE) != cached$receipt$sha256 ||
        !identical(cached$receipt$request_hash, cache_key) || !identical(cached$receipt$params, request$params) ||
        !identical(cached$receipt$origin, 'https://api.pbpstats.com') ||
        !identical(cached$receipt$spec_sha256, client$contract$spec_sha256)) stop('Cached request/content hash mismatch')
    payload <- jsonlite::fromJSON(rawToChar(cached$bytes), simplifyVector = FALSE)
    validation <- pbpstats_api_validate(payload, request, games)
    return(list(payload = payload, receipt = cached$receipt, validation = validation, reused = TRUE))
  }
  if (account$attempts >= plan$max_requests) stop('Public-read request cap exhausted; no request sent')
  delay <- if (is.na(state$next_allowed)) 0 else as.numeric(difftime(state$next_allowed, client$now(), units = 'secs'))
  if (delay > 60) stop('Provider cooldown active; no automatic retry or long blocking wait')
  if (delay > 0) client$wait(delay)
  account$attempts <- account$attempts + 1L; state$plans[[id]] <- account
  state$next_allowed <- client$now() + plan$min_interval_seconds; saveRDS(state, state_path)
  response <- tryCatch(client$transport(paste0('https://api.pbpstats.com', request$path), request$params, plan$max_response_bytes),
    error = function(e) stop('Public API transport failed; attempt retained; no retry or response-body logging', call. = FALSE))
  if (!is.null(response$retry_after)) {
    retry <- suppressWarnings(as.numeric(response$retry_after))
    if (!is.finite(retry)) retry <- as.numeric(difftime(as.POSIXct(strptime(response$retry_after, '%a, %d %b %Y %H:%M:%S GMT', tz = 'UTC')), client$now(), units = 'secs'))
    if (length(retry) == 1L && is.finite(retry) && retry > 0) state$next_allowed <- max(state$next_allowed, client$now() + retry)
  }
  saveRDS(state, state_path)
  if (!identical(as.integer(response$status), 200L)) stop('Public API non-success status; no redirects, retries or error-body logging')
  bytes <- response$body; if (is.character(bytes)) bytes <- charToRaw(bytes)
  if (!is.raw(bytes) || length(bytes) > plan$max_response_bytes) stop('Response exceeds the bounded byte limit')
  payload <- tryCatch(jsonlite::fromJSON(rawToChar(bytes), simplifyVector = FALSE), error = function(e) stop('Invalid public API JSON; body not logged'))
  validation <- pbpstats_api_validate(payload, request, games)
  receipt <- list(provider = 'pbpstats_public_api', origin = 'https://api.pbpstats.com', endpoint = endpoint,
    params = request$params, request_hash = cache_key, spec_sha256 = client$contract$spec_sha256,
    interface_sha256 = digest::digest(client$contract, algo = 'sha256'),
    sha256 = digest::digest(bytes, algo = 'sha256', serialize = FALSE), received_at = client$now(),
    etag = response$etag, last_modified = response$last_modified, plan_id = plan$plan_id,
    independent = FALSE, access_basis = plan$access_basis, retention = if (disk) 'per_private_written_receipt' else 'unverified_memory_only',
    publication_permission = 'unverified', live_transport = identical(client$transport, pbpstats_api_transport))
  if (disk) receipt$retention_evidence_sha256 <- plan$cache_permission$evidence_sha256
  if (disk) {
    dir.create(client$cache_dir, recursive = TRUE, showWarnings = FALSE)
    raw_path <- file.path(client$cache_dir, paste0(receipt$sha256, '.json'))
    if (file.exists(raw_path)) {
      if (file_sha256(raw_path) != receipt$sha256) stop('Immutable raw cache differs')
    } else writeBin(bytes, raw_path)
    receipt$raw_path <- raw_path
    receipt_hash <- digest::digest(receipt, algo = 'sha256')
    receipt_path <- file.path(client$cache_dir, paste0(receipt_hash, '-receipt.rds'))
    if (!file.exists(receipt_path)) saveRDS(receipt, receipt_path)
    state$cache[[cache_key]] <- list(receipt_path = receipt_path, receipt_sha256 = file_sha256(receipt_path))
    saveRDS(state, state_path)
  }
  client$memory[[cache_key]] <- list(bytes = bytes, receipt = receipt)
  list(payload = payload, receipt = receipt, validation = validation, reused = FALSE)
}
