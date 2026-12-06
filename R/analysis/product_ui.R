prototype_token_style <- function(tokens, theme = 'dark') {
  colors <- tokens[[theme]]
  paste(c(paste0('--', names(colors), ':', unlist(colors)), paste0('--type:', tokens$font),
          paste0('--space:', tokens$space, 'px'), paste0('--round:', tokens$radius, 'px')), collapse=';')
}

prototype_card_view <- function(card, methodology = '#methodology') {
  t <- htmltools::tags
  t$article(class='collectible', style=paste0('--foil:', card$tokens$editions[[card$edition_kind]]),
    'aria-label'=paste(card$name, 'collectible player card'),
    t$div(class='card-mast', t$span("What's Your Bias?"), t$span(card$presentation$rarity)),
    t$div(class='card-art', t$div(class='court-ball', 'aria-hidden'='true'),
      t$div(class='art-label', t$strong(card$label), t$span(card$edition_range),
            t$span(prototype_competitions[[card$competition]]))),
    t$header(class='card-name', t$h2(card$name),
             t$p(paste(card$coverage$games,'observed games ·', ifelse(
               is.na(card$coverage$minutes),'minutes unavailable',paste(card$coverage$minutes,'minutes'))))),
    t$dl(class='card-stats', lapply(card$observed, function(item)
      t$div(t$dt(prototype_metrics[[item$id]]),t$dd(prototype_value(item$value,item$id))))),
    t$div(class='card-section', t$h3('Attributes'), t$p('Methods pending')),
    t$dl(class='slots', lapply(card$relative_attributes,function(item)
      t$div(t$dt(t$span(class='slot-icon', 'aria-hidden'='true', item$icon), item$id),
            t$dd(t$span('aria-hidden'='true','—'),t$span(class='sr-only', 'Unavailable'))))),
    t$div(class='card-design', t$h3('Character design'),
      t$dl(lapply(c(archetype='Archetype',signature='Signature ability',strengths='Strengths',tradeoffs='Trade-offs'),
        function(label) {
          t$div(t$dt(label),t$dd('Pending'))
        }))),
    t$footer(class='card-foot', t$span(paste('Snapshot',substr(card$snapshot_utc,1,10))),
      t$a(href=methodology,'Sources & methods')))
}

prototype_stat_table <- function(profiles, keys = names(prototype_metrics)) {
  table <- data.frame(Metric = unname(prototype_metrics[keys]), check.names=FALSE)
  for (i in seq_along(profiles)) table[[names(profiles)[i]]] <- vapply(keys, function(key)
    prototype_value(profiles[[i]]$stats[[key]],key),character(1))
  rbind(table, as.list(setNames(c('Observed games',vapply(profiles,function(p)
    as.character(p$stats$games_played),character(1))),names(table))))
}

prototype_html_table <- function(data, caption) {
  t <- htmltools::tags
  t$div(class='scroll-table', tabindex='0', role='region', 'aria-label'=caption,
    t$table(t$caption(caption),t$thead(t$tr(lapply(names(data),function(n) t$th(scope='col',n)))),
      t$tbody(lapply(seq_len(nrow(data)),function(i)
        t$tr(lapply(seq_along(data),function(j) {
          value <- as.character(data[[j]][i])
          if (j == 1) t$th(scope='row',value) else t$td(value)
        }))))))
}

prototype_methods <- function(profile) {
  t <- htmltools::tags
  t$details(id='methodology', open=NA,
    t$summary('Coverage and methodology'),
    t$p('Games count recorded participation. Per-game rates use played games. Shooting rates use summed makes and attempts. Approximate TS% uses points / [2 × (FGA + 0.44 × FTA)]. Missing denominators display as a dash.'),
    t$p(sprintf('Selected edition: %s recorded DNP and %s unresolved participation rows. Career trends cover available observations through 2024–25.',
      profile$stats$dnp_rows,profile$stats$unknown_participation_rows)),
    if ('inventory_games' %in% names(profile$stats))
      t$p(sprintf('Schedule coverage in the edition scope: %s of %s inventory games contain player boxes. This is a team or league denominator.',
        profile$stats$games_with_player_box,profile$stats$inventory_games)),
    t$p(paste('Snapshot:',profile$manifest$source_snapshot_utc)),
    t$p(paste(unique(profile$source$attribution),collapse=' / ')),
    t$details(t$summary('Dataset IDs'),t$ul(lapply(profile$source$dataset_id,t$li))))
}

prototype_stints_table <- function(profile) {
  p <- profile$stints
  data.frame(Season=p$season, Team=p$team, Games=p$games_played,
             From=format(p$first_box_date), Through=format(p$last_box_date))
}
