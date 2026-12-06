prototype_png <- function(file, width, height) {
  grDevices::png(file, width = width, height = height, res = 120,
                 type = if (capabilities('cairo')) 'cairo' else getOption('bitmapType'))
}

draw_prototype_card <- function(card, file) {
  prototype_png(file, 760, 1080)
  on.exit(grDevices::dev.off())
  par(mar = rep(0, 4), xaxs = 'i', yaxs = 'i', family = 'sans')
  plot.new()
  plot.window(c(0,760), c(0,1080))
  tokens <- card$tokens
  ink <- tokens$dark$ink
  muted <- tokens$dark$muted
  foil <- tokens$editions[[card$edition_kind]]
  txt <- function(x, y, value, size = 1, col = ink, bold = FALSE, align = 0)
    text(x,y,value,cex=size,col=col,font=if (bold) 2 else 1,adj=c(align,.5))
  polygon(c(0,760,760,0),c(0,0,1080,1080),col=tokens$dark$bg,border=NA)
  polygon(c(20,710,740,740,50,20),c(50,20,50,1060,1060,1030),
          col='#21182F',border=foil,lwd=2)
  rect(41,799,719,1010,col='#382451',border=NA)
  # Original court geometry and movement lines. The motif depicts no person.
  for (i in seq(54, 688, 15))
    segments(i,805,min(i+117,718),1007,col=grDevices::adjustcolor(foil,.095),lwd=1.5)
  rect(470,823,708,991,border=grDevices::adjustcolor(foil,.45),lwd=2)
  rect(630,874,708,943,border=grDevices::adjustcolor(foil,.6),lwd=2)
  theta <- seq(0,2*pi,length.out=100)
  x <- 572 + 67*cos(theta); y <- 910 + 67*sin(theta)
  polygon(x,y,col=foil,border='#1B152A',lwd=3)
  lines(x, y, col='#181020', lwd=2)
  lines(572 + 24*cos(theta),y,col='#181020',lwd=2)
  segments(507,910,637,910,col='#181020',lwd=2)
  segments(530,858,614,962,col='#181020',lwd=2)
  txt(57,1033,toupper(tokens$brand),.91,ink,TRUE)
  txt(704,1033,toupper(card$presentation$rarity),.81,foil,TRUE,1)
  txt(58,962,card$label,1.4,foil,TRUE)
  txt(58,923,card$edition_range,1.05)
  txt(58,882,prototype_competitions[[card$competition]],.94,muted)
  txt(57,758,card$name,if(nchar(card$name) > 20) 1.9 else 2.35,ink,TRUE)
  txt(58,710,sprintf('%s observed games  /  %s minutes', card$coverage$games,
                    ifelse(is.na(card$coverage$minutes),'unavailable',format(card$coverage$minutes,trim=TRUE))),.95,muted)
  for (i in seq_along(card$observed)) {
    x <- 54 + (i-1)*164
    item <- card$observed[[i]]
    rect(x,595,x+154,681,col='#312241',border=NA)
    labels <- c('PTS / GAME','AST / GAME','REB / GAME','APPROX. TS%')
    txt(x+10,657,labels[i],.66,muted,TRUE)
    txt(x+10,621,prototype_value(item$value,item$id),1.47,foil,TRUE)
  }
  txt(57,559,'ATTRIBUTES',.83,foil,TRUE)
  txt(703,559,'METHODS PENDING',.74,muted,TRUE,1)
  for (i in seq_along(card$relative_attributes)) {
    x <- 54 + ((i-1) %% 4)*164
    y <- 485 - ((i-1) %/% 4)*61
    item <- card$relative_attributes[[i]]
    rect(x,y,x+154,y+52,col='#21192D',border='#574464')
    txt(x+10,y+26,item$id,.83,ink,TRUE)
    txt(x+143,y+26,'—',.92,muted,TRUE,1)
  }
  segments(54,396,702,396,col='#574464')
  txt(57,366,'CHARACTER DESIGN',.83,foil,TRUE)
  pairs <- c('Archetype','Signature ability','Strengths','Trade-offs')
  values <- unlist(card$gameplay[c('archetype','signature','strengths','tradeoffs')])
  for (i in seq_along(pairs)) {
    y <- 321 - (i-1)*39
    txt(58,y,pairs[i],.9,ink)
    txt(701,y,values[i],.83,muted,FALSE,1)
  }
  segments(54,175,702,175,col='#574464')
  txt(58,147,paste('Snapshot', substr(card$snapshot_utc,1,10)),.81,foil,TRUE)
  txt(58,111,'Source attribution and methods accompany the edition profile',.76,muted)
  txt(58,76,'Original court artwork  /  Prototype edition',.79,muted)
  txt(701,46,card$player_id,.69,muted,FALSE,1)
  invisible(file)
}

prototype_chart <- function(series, key, tokens, theme = 'dark', dates = TRUE, axis_label = NULL) {
  colors <- unlist(tokens[[theme]])
  series <- Filter(function(s) any(is.finite(s$y)), series)
  if (!length(series)) {
    plot.new()
    text(.5,.5,'No recorded values for this selection.')
    return(invisible(NULL))
  }
  plot_colors <- if (theme == 'dark') unlist(tokens$chart) else c('#5834A0','#9A5100')
  par(bg=colors['panel'], fg=colors['muted'], col.axis=colors['muted'],
      col.lab=colors['ink'], mar=c(4,4.5,2.4,1.5), las=1)
  xx <- unlist(lapply(series, function(s) as.numeric(s$x)))
  yy <- unlist(lapply(series, function(s) s$y))
  plot(range(xx), range(yy,finite=TRUE), type='n', xaxt=if(dates) 'n' else 's',
       xlab=if(dates) 'Game date' else 'Season start year',
       ylab=if (is.null(axis_label)) prototype_metrics[[key]] else axis_label)
  if (dates) suppressWarnings(axis.Date(1, as.Date(range(xx),origin='1970-01-01'),
                                         format='%b %d', col.axis=colors['muted']))
  abline(h=axTicks(2),col=colors['line'],lty=3)
  for (i in seq_along(series)) {
    s <- series[[i]]
    lines(as.numeric(s$x),s$y,type='o',pch=c(16,17)[i],lwd=2,col=plot_colors[i])
  }
  legend('top',legend=names(series),col=plot_colors[seq_along(series)],pch=c(16,17)[seq_along(series)],
         lty=1,bty='n',text.col=colors['ink'],cex=.82,xpd=NA,inset=c(0,-.075),x.intersp=.65)
}
