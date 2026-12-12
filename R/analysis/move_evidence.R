move_wilson <- function(makes, attempts) {
  z <- stats::qnorm(.975)
  p <- publication_ratio(makes, attempts)
  center <- (makes + z^2/2)/(attempts + z^2)
  half <- z*sqrt(attempts*p*(1-p)+z^2/4)/(attempts+z^2)
  data.frame(fg_low=pmax(0,center-half),fg_high=pmin(1,center+half))
}

move_coverage <- function(teams, keys=character()) {
  teams |>
    dplyr::group_by(dplyr::across(dplyr::all_of(keys))) |>
    dplyr::summarise(games=dplyr::n_distinct(game_id),
      certified_games=dplyr::n_distinct(game_id[covered]), box_fga=sum(fga),
      nba_checked=sum(!is.na(nba_fga)), nba_checked_fga=sum(nba_fga,na.rm=TRUE),
      certified=sum(cert_fga,na.rm=TRUE), gap=box_fga-certified,
      coverage=certified/box_fga, identified=sum(identified,na.rm=TRUE),
      unassigned=certified-identified, tips=sum(tips,na.rm=TRUE),
      unknown=sum(unknown,na.rm=TRUE), share=publication_ratio(identified,certified),
      .groups="drop")
}

move_exposure <- function(p, strict) {
  p |>
    dplyr::mutate(use=if (strict) aligned else covered) |>
    dplyr::group_by(player_id,name) |>
    dplyr::summarise(appearances=dplyr::n(), box_fga=sum(fga),
      missing_games=sum(!covered), missing_fga=sum(fga[!covered]),
      discordant_games=sum(covered & !aligned), discordant_fga=sum(fga[covered & !aligned]),
      games=sum(use), attempts_observed=sum(cert_fga[use]), matched_box_fga=sum(fga[use]),
      fga_coverage=publication_ratio(matched_box_fga,box_fga),
      game_coverage=games/appearances, identified=sum(identified[use]),
      unassigned=attempts_observed-identified, tips=sum(tips[use]), unknown=sum(unknown[use]),
      invalid_minutes=sum(use & (is.na(minutes) | minutes<=0)),
      minutes_observed=if (games>0 && !invalid_minutes) sum(minutes[use]) else NA_real_,
      .groups="drop")
}

# Indirect standardization. Remove ALL shots by this player from each reference.
move_compare <- function(shots, prior=20, min_reference=100) {
  value <- c("move_family","points_attempted")
  cells <- c(value,"band")
  s <- dplyr::mutate(shots, band=cut(distance_ft,c(-Inf,4,10,16,23,27,Inf)))
  totals <- function(keys) s |>
    dplyr::group_by(dplyr::across(dplyr::all_of(keys))) |>
    dplyr::summarise(n=dplyr::n(),y=sum(made),.groups="drop")
  peers <- function(keys) {
    totals(c(keys,"player_id")) |>
      dplyr::left_join(totals(keys),by=keys,suffix=c("","_all")) |>
      dplyr::mutate(peer_n=n_all-n,peer_fg=publication_ratio(y_all-y,peer_n))
  }
  model <- peers(cells) |>
    dplyr::left_join(dplyr::select(peers(value),-n,-y,-n_all,-y_all),
      by=c(value,"player_id"),suffix=c("","_value")) |>
    dplyr::mutate(fallback=is.na(band) | peer_n<min_reference,
      ref_n=ifelse(fallback,peer_n_value,peer_n),
      ref_fg=ifelse(ref_n>=min_reference,ifelse(fallback,peer_fg_value,peer_fg),NA_real_),
      expected=points_attempted*ref_fg,
      pooled=points_attempted*(y+prior*ref_fg)/(n+prior))
  dplyr::left_join(s, dplyr::select(model,player_id,move_family,points_attempted,band,
    fallback,ref_n,expected,pooled),by=c(cells,"player_id"))
}

move_percentile <- function(x, eligible) {
  ans <- rep(NA_real_,length(x))
  i <- which(eligible & !is.na(x))
  if (length(i)>=30) ans[i] <- (rank(x[i],ties.method="average")-.5)/length(i)
  ans
}

move_rank_bound <- function(own, rival, eligible, worst=FALSE) {
  ans <- rep(NA_integer_,length(own))
  i <- which(eligible & !is.na(own) & !is.na(rival))
  if (length(i)>=30) ans[i] <- vapply(i,function(j) {
    others <- rival[setdiff(i,j)]
    1L + if (worst) sum(others>=own[j]) else sum(others>own[j])
  },integer(1))
  ans
}

move_tier <- function(attempts, active_games, half_min, usage_pct, fga_coverage,
                      game_coverage, width, pooled_delta, largest_share) {
  enough <- attempts>=25 & active_games>=12 & half_min>=4 & usage_pct>=.50 &
    fga_coverage>=.90 & game_coverage>=.90 & width<=.37 &
    pooled_delta>=-.05 & largest_share<=.25
  dplyr::case_when(
    enough & attempts>=100 & active_games>=35 & half_min>=15 & usage_pct>=.95 &
      width<=.20 & pooled_delta>=.03 ~ "Signature",
    enough & attempts>=65 & active_games>=25 & half_min>=10 & usage_pct>=.80 &
      width<=.24 & pooled_delta>=0 ~ "Core",
    enough & attempts>=40 & active_games>=18 & half_min>=6 & usage_pct>=.65 &
      width<=.30 & pooled_delta>=-.025 ~ "Utility",
    enough ~ "Minor Utility",
    TRUE ~ "Withheld")
}

move_summary <- function(s, p, strict=TRUE, prior=20) {
  exposures <- move_exposure(p, strict)
  # Split a player's covered schedule in chronological order, including games with no move.
  calendar <- p |>
    dplyr::filter(if (strict) aligned else covered) |>
    dplyr::arrange(game_date,game_id) |>
    dplyr::group_by(player_id) |>
    dplyr::transmute(game_id,early=dplyr::row_number()<=floor(dplyr::n()/2)) |>
    dplyr::ungroup()
  attempts <- s |>
    dplyr::filter(!is.na(move_family), !strict | aligned) |>
    dplyr::select(player_id,game_id,move_family,points_attempted,made,points,distance_ft) |>
    dplyr::left_join(calendar,by=c("player_id","game_id")) |>
    move_compare(prior)
  stopifnot(!anyNA(attempts$early))
  stats <- attempts |>
    dplyr::group_by(player_id,move_family,game_id) |>
    dplyr::summarise(n=dplyr::n(),made_n=sum(made),threes=sum(points_attempted==3),
      scored=sum(points),expected=sum(expected),pooled=sum(pooled),early=dplyr::first(early),
      fallback=sum(fallback),unsupported=sum(is.na(expected)),.groups="drop") |>
    dplyr::group_by(player_id,move_family) |>
    dplyr::summarise(attempts=sum(n),makes=sum(made_n),three_fga=sum(threes),
      points=sum(scored),active_games=dplyr::n(),first_games=sum(early),
      last_games=sum(!early),largest_share=max(n)/attempts,
      fallback_n=sum(fallback),unsupported_n=sum(unsupported),
      peer_ppa=sum(expected)/attempts,pooled_ppa=sum(pooled)/attempts,
      delta=sum(scored-expected)/attempts,
      # Ratio estimator with games as clusters, conditional on the reference rates.
      cluster_se=if (active_games>=10) sqrt(active_games/(active_games-1)*
        sum((scored-expected-n*delta)^2))/attempts else NA_real_, .groups="drop")
  out <- dplyr::cross_join(exposures,data.frame(move_family=move_families())) |>
    dplyr::left_join(stats,by=c("player_id","move_family")) |>
    dplyr::mutate(dplyr::across(c(attempts:last_games,fallback_n,unsupported_n),
      ~ifelse(games>0, dplyr::coalesce(.x,0L), NA_real_)),
      misses=attempts-makes, fg=publication_ratio(makes,attempts), ppa=publication_ratio(points,attempts),
      per_game=publication_ratio(attempts,games), per36=publication_ratio(attempts,minutes_observed,36),
      usage=publication_ratio(attempts,attempts_observed), pooled_delta=pooled_ppa-peer_ppa,
      delta_low=delta-stats::qt(.975,pmax(1,active_games-1))*cluster_se,
      delta_high=delta+stats::qt(.975,pmax(1,active_games-1))*cluster_se,
      # Worst-case bounds concern excluded box attempts only, conditional on accepted labels.
      usage_floor=if (strict) publication_ratio(attempts,box_fga) else NA_real_,
      usage_ceiling=if (strict) publication_ratio(attempts+box_fga-matched_box_fga,box_fga) else NA_real_,
      rankable=games>=30 & attempts_observed>=250 & fga_coverage>=.90 & game_coverage>=.90)
  out <- dplyr::bind_cols(out,move_wilson(out$makes,out$attempts))
  out |>
    dplyr::group_by(move_family) |>
    dplyr::mutate(reference_players=sum(rankable), usage_pct=move_percentile(usage,rankable),
      best_rank=move_rank_bound(usage_ceiling,usage_floor,rankable),
      worst_rank=move_rank_bound(usage_floor,usage_ceiling,rankable,TRUE),
      width=fg_high-fg_low,half_min=pmin(first_games,last_games),
      tier=move_tier(attempts,active_games,half_min,usage_pct,fga_coverage,game_coverage,
                     width,pooled_delta,largest_share),
      unpooled_tier=move_tier(attempts,active_games,half_min,usage_pct,fga_coverage,game_coverage,
                              width,delta,largest_share),
      decision=dplyr::case_when(
        tier!="Withheld" ~ "meets tier gates",
        is.na(fga_coverage) | fga_coverage<.90 | game_coverage<.90 ~ "coverage",
        !rankable | is.na(usage_pct) ~ "reference eligibility",
        attempts<25 ~ "volume",
        active_games<12 | half_min<4 | largest_share>.25 ~ "game spread",
        usage_pct<.50 ~ "relative use",
        is.na(width) | width>.37 ~ "precision",
        is.na(pooled_delta) ~ "no comparison",
        TRUE ~ "relative scoring")) |>
    dplyr::ungroup() |>
    dplyr::arrange(player_id,move_family)
}
