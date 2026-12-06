root <- if (file.exists('scripts/load.R')) '.' else '..'
root <- normalizePath(root, winslash='/')
data <- withr::with_dir(root, {
  source('scripts/load.R')
  load_product_snapshot()
})
library(shiny)
t <- tags
collection_ids <- names(data$collection$players)
available_ids <- unique(data$player_season$player_id[data$player_season$games_played > 0L])
all_ids <- data$players$player_id[data$players$player_id %in% available_ids]
all_ids <- all_ids[order(data$players$name[match(all_ids, data$players$player_id)])]
player_choices <- list('Featured collection' = setNames(collection_ids, unlist(data$collection$players)),
  'League archive' = setNames(setdiff(all_ids, collection_ids),
    vapply(setdiff(all_ids, collection_ids),function(id) prototype_label(data,id),character(1))))
select <- function(id,label,choices,selected=NULL) selectInput(id,label,choices,selected=selected,selectize=FALSE)
panel <- function(title, ...) t$section(class='panel-box', t$h2(title), ...)
plot_panel <- function(title,id,alt,height=265) panel(title,
  t$div(role='img','aria-label'=alt,plotOutput(id,height=height)))

ui <- fluidPage(
  title="What's Your Bias? | Player collection",
  t$head(t$link(rel='stylesheet',type='text/css',href='bias.css')),
  t$div(id='bias', class='bias', style=prototype_token_style(data$tokens),
    tags$script(HTML("Shiny.addCustomMessageHandler('palette', function(style) { document.getElementById('bias').style.cssText = style; });")),
    t$a(href='#main',class='skip-link','Skip to player explorer'),
    t$header(class='top-bar',t$div(class='wrap',t$span(class='wordmark',data$tokens$brand),
      t$span(class='snapshot-label','Historical collection \u00b7 through 2024\u201325'))),
    t$main(id='main',class='wrap',tabindex='-1',
      t$div(class='hero', t$h1('Player collection'), t$p('Explore a season, follow a career, or compare two players across the league.')),
      t$div(class='controls',
        select('player','Player',player_choices,collection_ids[1]),
        select('season','Season',sort(unique(data$player_season$season),decreasing=TRUE),'2024-25'),
        select('competition','Competition',setNames(names(prototype_competitions),prototype_competitions)),
        select('edition','Edition',c('All teams'='all','LAL'='espn:13','DAL'='espn:6','Observed career'='career'),'espn:13'),
        select('theme','Appearance',c('Dark'='dark','Light'='light'))),
      tabsetPanel(id='section',
        tabPanel('Profile',value='profile',
          t$div(class='product-grid',
            t$div(uiOutput('card'),t$div(class='actions',downloadButton('card_png','Download card PNG'))),
            t$div(class='profile-main',
              panel('Edition statistics',uiOutput('summary')),
              plot_panel('Game progression','profile_games','Game-by-game points in the selected edition. A game list is available below.'),
              panel('Game log',t$details(t$summary('Show observed games'),uiOutput('game_table'))),
              plot_panel('Career trend','history','Observed points per game by season in the selected competition.'),
              panel('Observed team history',uiOutput('stints')),
              panel('League context',t$div(role='img','aria-label'='League true-shooting distribution with selected edition marked.',
                plotOutput('profile_reference',height=265)),uiOutput('profile_reference_text')),
              panel('Data notes',uiOutput('methods'))))),
        tabPanel('Compare',value='compare',
          t$div(class='controls comparison-controls',
            select('other','Comparison player',player_choices,'espn:3112335'),
            select('other_team','Comparison scope',c('All teams'='all')),
            select('metric','Chart metric',setNames(names(prototype_metrics),prototype_metrics))),
          t$div(class='comparison-grid', panel('Side by side',uiOutput('comparison')),
            panel('League distribution',t$div(role='img','aria-label'='Comparison markers and workload-qualified league distribution.',
              plotOutput('compare_reference',height=265)),uiOutput('compare_reference_text'))),
          plot_panel('Game-by-game comparison','comparison_games','Game observations for both selected players using actual game dates.',330),
          t$details(class='panel-box',t$summary('Show comparison game values'),uiOutput('compare_games_table')),
          t$p(class='muted','Each dot is an observed game. The tables show edition-level rates and counts.'))))))

server <- function(input, output, session) {
  choices <- function(id) {
    x <- data$player_team_season
    found <- unique(x$team_id[x$player_id == id & x$season == input$season &
      x$competition == input$competition & x$games_played > 0L])
    c('All teams'='all',setNames(found,prototype_team(data,found,input$season)))
  }
  observeEvent(list(input$player,input$season,input$competition), {
    opts <- c(choices(input$player),'Observed career'='career')
    current <- isolate(input$edition)
    updateSelectInput(session,'edition',choices=opts,
      selected=if (!is.null(current) && current %in% opts) current else 'all')
  })
  observeEvent(list(input$other,input$season,input$competition), {
    opts <- choices(input$other)
    current <- isolate(input$other_team)
    updateSelectInput(session,'other_team',choices=opts,
      selected=if (!is.null(current) && current %in% opts) current else 'all')
  })
  observeEvent(input$theme, session$sendCustomMessage('palette', prototype_token_style(data$tokens,input$theme)))
  active <- reactive({
    req(input$player,input$season,input$competition,input$edition)
    p <- prototype_profile(data,input$player,input$season,input$competition,input$edition)
    validate(need(!is.null(p), 'No player box rows for this selection. Try another season or edition.'))
    p
  })
  other <- reactive({
    req(input$other,input$other_team)
    p <- prototype_profile(data,input$other,input$season,input$competition,input$other_team)
    validate(need(!is.null(p), 'No comparison rows for this scope. Try another player or season.'))
    p
  })
  card <- reactive(prototype_card(active()))
  named <- function(p) paste(p$name, '\u00b7', p$label)
  compare <- reactive({
    validate(need(input$edition != 'career', 'Choose a season edition for a same-season comparison.'))
    p <- list(active(),other())
    names(p) <- make.unique(vapply(p,named,character(1)))
    p
  })
  output$card <- renderUI(prototype_card_view(card()))
  output$summary <- renderUI(prototype_html_table(
    prototype_stat_table(setNames(list(active()),active()$label)), 'Established statistics'))
  output$stints <- renderUI(prototype_html_table(prototype_stints_table(active()),'Observed regular or postseason team stints'))
  output$methods <- renderUI(prototype_methods(active()))
  output$game_table <- renderUI({
    p <- active()$games
    prototype_html_table(data.frame(Date=format(p$game_date),Team=prototype_team(data,p$team_id,p$season),
      Opponent=prototype_team(data,p$opponent_team_id,p$season),PTS=p$points,AST=p$assists,REB=p$rebounds,TOV=p$turnovers),
      'Recorded games in edition')
  })
  output$card_png <- downloadHandler(filename=function() paste0(gsub('[^a-z0-9]+','-',tolower(card()$card_id)),'.png'),
    content=function(file) draw_prototype_card(card(),file),contentType='image/png')
  game_series <- function(profiles,key) lapply(profiles,function(p)
    list(x=p$games$game_date,y=prototype_game_metric(p$games,key)))
  output$profile_games <- renderPlot({
    p <- active()
    prototype_chart(game_series(setNames(list(p),p$name),'points_per_game'),'points_per_game',data$tokens,input$theme,
                    axis_label='Points in game')
  },res=105)
  output$history <- renderPlot({
    p <- active()$history
    prototype_chart(setNames(list(list(x=as.numeric(substr(p$season,1,4)),y=p$points_per_game)),active()$name),
                    'points_per_game',data$tokens,input$theme,dates=FALSE)
  },res=105)
  output$comparison <- renderUI(prototype_html_table(prototype_stat_table(compare()), 'Selected edition statistics'))
  output$comparison_games <- renderPlot({
    p <- compare()
    key <- input$metric
    prototype_chart(game_series(p,key),key,data$tokens,input$theme,
                    axis_label=if (grepl('_per_game$',key)) sub(' / game',' in game',prototype_metrics[[key]]) else NULL)
  },res=105)
  output$compare_games_table <- renderUI({
    key <- input$metric
    rows <- do.call(rbind,lapply(compare(),function(p) {
      g <- p$games
      values <- prototype_game_metric(g,key)
      if (key %in% prototype_percent) values <- values / 100
      data.frame(Player=rep(named(p),nrow(g)), Date=format(g$game_date), Team=prototype_team(data,g$team_id,g$season),
                 Value=vapply(values,prototype_value,character(1),key=key))
    }))
    prototype_html_table(rows,paste(prototype_metrics[[key]],'by observed appearance'))
  })
  distribution <- function(profiles,key) {
    values <- prototype_reference(data,input$season,input$competition,key)
    validate(need(length(values) && all(vapply(profiles,function(p) p$edition != 'career',logical(1))),
                  'League distributions are available for the validated 2024\u201325 regular-season cohort.'))
    multiplier <- if (key %in% prototype_percent) 100 else 1
    dots <- vapply(profiles,function(p) as.numeric(p$stats[[key]]) * multiplier,numeric(1))
    colors <- unlist(data$tokens[[input$theme]])
    marks <- if(input$theme == 'dark') unlist(data$tokens$chart) else c('#5834A0','#9A5100')
    par(bg=colors['panel'],fg=colors['muted'],col.axis=colors['muted'],col.lab=colors['ink'],mar=c(4,4.5,2.6,1),las=1)
    hist(values * multiplier,breaks=18,col=colors['line'],border=colors['panel'],xlim=range(c(values*multiplier,dots),na.rm=TRUE),
         main='',xlab=prototype_metrics[[key]],ylab='Players')
    abline(v=dots,col=marks[seq_along(dots)],lwd=2.5,lty=seq_along(dots))
    legend('topright',legend=vapply(profiles,named,character(1)),col=marks[seq_along(dots)],
           lty=seq_along(dots),bty='n',text.col=colors['ink'],cex=.72)
    mtext(sprintf('%s eligible players \u00b7 combined regular-season editions',length(values)),
          side=3,line=.65,col=colors['ink'],cex=.82)
  }
  output$profile_reference <- renderPlot(distribution(list(active()),'ts_pct_approx'),res=105)
  output$compare_reference <- renderPlot(distribution(compare(),input$metric),res=105)
  reference_text <- function(profiles,key) {
    values <- prototype_reference(data,input$season,input$competition,key)
    if (!length(values) || any(vapply(profiles,function(p) p$edition == 'career',logical(1)))) return(NULL)
    middle <- stats::quantile(values,c(.25,.5,.75),names=FALSE)
    t$p(class='muted',sprintf('%s eligible player-seasons. Middle half %s to %s, with a median of %s.',
      length(values),prototype_value(middle[1],key),prototype_value(middle[3],key),prototype_value(middle[2],key)))
  }
  output$profile_reference_text <- renderUI(reference_text(list(active()),'ts_pct_approx'))
  output$compare_reference_text <- renderUI(reference_text(compare(),input$metric))
}
shinyApp(ui,server)
