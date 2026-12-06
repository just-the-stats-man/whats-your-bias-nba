source('scripts/load.R')
args <- commandArgs(trailingOnly=TRUE)
out <- if(length(args)) args[1] else 'data/processed/product/sprint2'
dir.create(out,recursive=TRUE,showWarnings=FALSE)
data <- load_product_snapshot()
story <- prototype_luka_story(data)
collection <- lapply(names(data$collection$players), function(id)
  prototype_profile(data,id,data$collection$season,data$collection$competition,
    data$collection$teams[[id]]))
stopifnot(all(vapply(collection,function(p) !is.null(p) && p$stats$games_played > 0L,logical(1))))
cards <- c(collection,list(story[[1]],story[[3]],
  prototype_profile(data,story[[3]]$id,'2024-25','regular_season','career')))
tokens <- data$tokens
manifest <- lapply(cards,function(profile) {
  card <- prototype_card(profile)
  filename <- paste0(gsub('[^a-z0-9]+','-',tolower(card$card_id)),'.png')
  draw_prototype_card(card,file.path(out,filename))
  list(name=card$name, edition=card$label, games=card$coverage$games, image=filename)
})
jsonlite::write_json(manifest,file.path(out,'card-manifest.json'),pretty=TRUE,auto_unbox=TRUE)
t <- htmltools::tags
style <- paste(readLines('product/www/bias.css',warn=FALSE),collapse='\n')
intro <- function(title) t$div(class='hero',t$h1(title), t$p('2024\u201325 regular season \u00b7 Historical prototype'))
page <- function(body) t$html(lang='en',t$head(t$meta(charset='utf-8'),
  t$meta(name='viewport',content='width=device-width, initial-scale=1'),
  t$title("What's Your Bias? | Edition previews"),t$style(htmltools::HTML(style))),
  t$body(t$div(class='bias',style=prototype_token_style(tokens),
    t$header(class='top-bar',t$div(class='wrap',t$span(class='wordmark',tokens$brand))),
    t$main(class='wrap',body))))
p <- story[[2]]
prototype_png(file.path(out,'profile-game-trend.png'),900,390)
prototype_chart(list(Luka=list(x=p$games$game_date,y=p$games$points)), 'points_per_game',tokens,axis_label='Points in game')
invisible(grDevices::dev.off())
profile <- page(htmltools::tagList(intro(p$name),t$div(class='product-grid',
  t$div(prototype_card_view(prototype_card(p)),
    t$div(class='actions',t$a(class='button-link',href=manifest[[1]]$image,download=NA,'Download card PNG'),
          t$a(class='button-link',href='collection.html','Browse editions'))),
  t$div(class='profile-main',
    t$section(class='panel-box',t$h2('Edition statistics'),
      prototype_html_table(prototype_stat_table(list(LAL=p)),'Lakers regular-season stint')),
    t$section(class='panel-box',t$h2('Game progression'),
      t$img(src='profile-game-trend.png',alt='Points by date in 28 Lakers appearances',style='max-width:100%')),
    t$section(class='panel-box',t$h2('Observed team history'),
      prototype_html_table(prototype_stints_table(p),'Recorded team stints through 2024–25')),
    t$section(class='panel-box',prototype_methods(p))))))
htmltools::save_html(profile,file.path(out,'profile.html'))
gallery <- page(htmltools::tagList(intro('Edition previews'),
  t$p(t$a(href='profile.html','Open Lakers profile')),
  t$div(style='display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,280px),1fr));gap:16px;padding-bottom:32px',
    lapply(seq_along(cards),function(i) t$section(
      prototype_card_view(prototype_card(cards[[i]]),paste0('#source-',i)),
      t$p(t$a(href=manifest[[i]]$image,download=NA,'Download PNG')),
      prototype_methods(cards[[i]],paste0('source-',i)))))))
htmltools::save_html(gallery,file.path(out,'collection.html'))
draw_luka_story(story,file.path(out,'luka-trade.png'))
frames <- tempfile('wyb-frames-')
dir.create(frames)
positions <- c(seq(3L,48L,by=3L),50L)
images <- file.path(frames,sprintf('%02d.png',seq_along(positions)))
for(i in seq_along(positions)) draw_luka_story(story,images[i],positions[i])
gifski::gifski(c(images,rep(tail(images,1),5)),file.path(out,'luka-trade.gif'),
               width=960,height=720,delay=.32,loop=FALSE,progress=FALSE)
unlink(frames,recursive=TRUE)
cat('Rendered',length(cards),'cards, a responsive profile and two story graphics in',out,'\n')
