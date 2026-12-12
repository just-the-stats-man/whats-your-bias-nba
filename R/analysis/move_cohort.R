# Private, read-only consumer of the Phase 4 views. Never install or refresh views here.
move_families <- function() c("Stepback", "Floater", "Putback")

move_text_signal <- function(x) {
  x <- tolower(dplyr::coalesce(x, ""))
  hits <- cbind(grepl("\\bstep[ -]?back\\b", x),
                grepl("\\b(floater|floating)\\b", x),
                grepl("\\bput[ -]?back\\b", x))
  n <- rowSums(hits)
  ifelse(n > 1, "multiple", ifelse(n == 1, move_families()[max.col(hits, "first")], NA_character_))
}

classify_moves <- function(type_id, event_type, description) {
  labels <- c("132"="Step Back Jump Shot", "147"="Step Back Bank Jump Shot",
              "130"="Floating Jump Shot", "144"="Driving Floating Jump Shot",
              "145"="Driving Floating Bank Jump Shot", "125"="Layup Shot Putback",
              "138"="Putback Dunk Shot")
  i <- match(type_id, names(labels))
  j <- match(event_type, labels)
  structured <- rep(move_families(), c(2, 3, 2))[i]
  signal <- move_text_signal(description)
  status <- dplyr::case_when(
    xor(is.na(i), is.na(j)) | i != j ~ "code_label_conflict",
    signal == "multiple" | signal != structured ~ "conflicting_text",
    !is.na(structured) & !is.na(signal) ~ "structured_and_text",
    !is.na(structured) ~ "structured_only",
    type_id %in% c(94, 150) | event_type %in% c("Tip Shot", "Tip Dunk Shot") ~ "ambiguous_tip",
    !is.na(signal) ~ "text_only",
    grepl("\\brunner\\b", description, ignore.case=TRUE) ~ "ambiguous_runner",
    is.na(type_id) | is.na(event_type) | type_id == 91 ~ "unknown_type",
    TRUE ~ "outside_scope")
  data.frame(move_family=ifelse(startsWith(status, "structured"), structured, NA_character_),
             evidence_status=status, text_signal=signal)
}

read_move_cohort <- function(path) {
  con <- DBI::dbConnect(duckdb::duckdb(shared_home=FALSE), dbdir=path, read_only=TRUE)
  on.exit(DBI::dbDisconnect(con, shutdown=TRUE))
  query <- function(sql) DBI::dbGetQuery(con, sql)
  # Type 2 also covers the Cup final. Scope every relation to the same competition.
  cohort <- "WITH cohort AS (SELECT game_id,season,competition FROM games
    WHERE season='2024-25' AND competition='regular_season' AND completed) "
  get_rows <- function(sql) query(paste0(cohort, sql))
  inventory <- query("SELECT game_id FROM schedule_inventory
    WHERE season='2024-25' AND competition='regular_season'")
  games <- get_rows("SELECT game_id FROM cohort")
  publication_assert_key(games, "game_id", "games")
  stopifnot(nrow(games)==1230, setequal(games$game_id, inventory$game_id))
  control <- get_rows("SELECT count(*) n, count(distinct game_id) games, sum(made::int) makes
    FROM certified_shot_attempts JOIN cohort USING(game_id,season)")
  shots <- get_rows("SELECT s.*, competition, p.type_id, p.event_type, p.description,
    p.player_id pbp_player, p.team_id pbp_team, p.dataset_id pbp_dataset,
    r.possessions_status, r.lineups_status, r.version reconstruction_version,
    h.description linked_text, h.event_id linked_event, h.game_id linked_game, h.player_id linked_player
    FROM research_shots s JOIN cohort USING(game_id,season)
    LEFT JOIN pbp_events p USING(game_id,event_id)
    LEFT JOIN reconstruction_status r USING(game_id,season)
    LEFT JOIN historical_events h ON s.reference_snapshot_id=h.snapshot_id
      AND s.reference_source_row=h.source_row AND h.season='2024-25'
    ORDER BY s.game_id,s.event_id")
  teams <- get_rows("SELECT t.*, i.abbreviation, c.reference_game_id, c.reference_value reference_fga,
    c.independent, b.fga nba_fga, b.fga_status, b.snapshot_id nba_snapshot
    FROM research_team_games t JOIN cohort USING(game_id,season)
    LEFT JOIN team_identities i USING(team_id,season)
    LEFT JOIN reconciliation_checks c ON c.game_id=t.game_id AND c.team_id=t.team_id AND c.metric='fga'
    LEFT JOIN historical_game_links l ON t.game_id=l.espn_game_id AND t.season=l.season
    LEFT JOIN research_nba_team_boxes b ON b.game_id=l.nba_game_id AND b.is_home=t.is_home
      AND b.season=t.season AND b.game_id LIKE 'nba:002%'
    ORDER BY t.game_id,t.team_id")
  players <- get_rows("SELECT b.*, p.name FROM research_player_games b
    JOIN cohort USING(game_id,season) LEFT JOIN players p USING(player_id)
    ORDER BY game_id,player_id")
  checks <- get_rows("SELECT game_id,team_id,metric,observed,expected,status
    FROM shot_recovery_checks JOIN cohort USING(game_id,season)
    WHERE status!='match' ORDER BY game_id,team_id,metric")
  exclusions <- get_rows("SELECT game_id,reason,count(*) candidates
    FROM research_shot_exclusions JOIN cohort USING(game_id,season)
    GROUP BY ALL ORDER BY game_id,reason")
  list(shots=shots,teams=teams,players=players,control=control,games=games,
       checks=checks,exclusions=exclusions)
}

move_validate_events <- function(s, control) {
  publication_assert_key(s, c("game_id","event_id"), "shot attempts")
  stopifnot(nrow(s)>0, nrow(s)==control$n, length(unique(s$game_id))==control$games,
    sum(s$made)==control$makes, all(s$certification_status=="certified"),
    all(s$points_attempted %in% 2:3), all(s$player_id==s$pbp_player),
    all(s$team_id==s$pbp_team), all(s$canonical_event_dataset_id==s$pbp_dataset))
}

move_box_check <- function(box, s, keys) {
  publication_assert_key(box, keys, "box")
  counts <- s |>
    dplyr::group_by(dplyr::across(dplyr::all_of(keys))) |>
    dplyr::summarise(cert_fga=dplyr::n(), cert_fgm=sum(made),
      cert_fg3a=sum(points_attempted==3), cert_fg3m=sum(made & points_attempted==3),
      identified=sum(!is.na(move_family)), tips=sum(evidence_status=="ambiguous_tip"),
      unknown=sum(evidence_status=="unknown_type"), .groups="drop")
  if (nrow(dplyr::anti_join(counts, box, by=keys))) stop("Unmatched shooter or team")
  box |>
    dplyr::left_join(counts, by=keys) |>
    dplyr::mutate(covered=game_id %in% s$game_id,
      # Zeros are valid only inside certified games (e.g. a zero-FGA appearance).
      dplyr::across(c(cert_fga:unknown), ~ifelse(covered,dplyr::coalesce(.x,0L),NA_integer_)),
      aligned=covered & cert_fga==fga & cert_fgm==fgm & cert_fg3a==fg3a & cert_fg3m==fg3m)
}

build_move_cohort <- function(x) {
  s <- x$shots
  move_validate_events(s, x$control)
  s <- cbind(s, classify_moves(s$type_id,s$event_type,s$description))
  linked <- which(s$reference_outcome_checked %in% TRUE)
  stopifnot(all(s$linked_event[linked]==s$reference_event_id[linked]),
            all(s$linked_game[linked]==s$reference_game_id[linked]),
            all(s$linked_player[linked]==s$reference_player_id[linked]))
  s$linked_signal <- ifelse(seq_len(nrow(s)) %in% linked, move_text_signal(s$linked_text), NA_character_)
  s$linked_text_available <- seq_len(nrow(s)) %in% linked & !is.na(s$linked_text)
  s$linked_text <- NULL
  s$points <- as.integer(s$made)*s$points_attempted
  s$distance_ft <- ifelse(s$coordinate_status=="observed" &
    s$coordinate_system=="espn_hoopr_centered_feet_home_positive",
    sqrt((s$x-ifelse(s$is_home,41.75,-41.75))^2+s$y^2), NA_real_)
  team_keys <- c("game_id","team_id")
  player_keys <- c(team_keys,"player_id")
  teams <- move_box_check(x$teams,s,team_keys)
  stopifnot(setequal(teams$game_id,x$games$game_id), all(table(teams$game_id)==2),
    all(table(teams$team_id)==82), !anyNA(teams$fga), all(teams$aligned[teams$covered]),
    all(is.na(teams$nba_fga) | (teams$fga_status=="observed" & teams$nba_fga==teams$fga)),
    all(is.na(teams$reference_fga) | teams$reference_fga==teams$fga))
  p <- x$players
  publication_assert_key(p, c("game_id","player_id"), "player games")
  stopifnot(!anyNA(p$name), !anyNA(p$fga[p$participation_status=="observed_participation"]))
  totals <- p |> dplyr::group_by(game_id,team_id) |>
    dplyr::summarise(player_fga=sum(fga,na.rm=TRUE),.groups="drop")
  stopifnot(nrow(totals)==nrow(teams),
    all(dplyr::left_join(teams,totals,by=team_keys)$player_fga==teams$fga))
  appearances <- move_box_check(p[p$participation_status=="observed_participation",],s,player_keys)
  stopifnot(!anyNA(appearances$aligned), sum(appearances$fga)==sum(teams$fga))
  s <- dplyr::left_join(s,appearances[c(player_keys,"aligned")],by=player_keys)
  list(shots=s, team_games=teams, player_games=appearances,
       participation=p |> dplyr::group_by(player_id,name) |>
         dplyr::summarise(played=sum(participation_status=="observed_participation"),
           dnp=sum(participation_status=="recorded_DNP"),
           unresolved=dplyr::n()-played-dnp,.groups="drop"),
       failed_checks=x$checks, exclusions=x$exclusions)
}
