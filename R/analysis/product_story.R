draw_luka_story <- function(profiles, file, through = 50L) {
  prototype_png(file, 1200, 900)
  on.exit(grDevices::dev.off())
  tokens <- profiles[[1]]$tokens
  dark <- tokens$dark
  palette <- unlist(tokens$chart)
  p <- profiles[[3]]$games
  n <- nrow(p)
  stopifnot(through >= 1L, through <= n, all(p$team_id %in% c('espn:6','espn:13')),
            all(is.finite(p$points)))
  par(mar=rep(0,4),xaxs='i',yaxs='i',bg=dark$bg,family='sans')
  plot.new()
  plot.window(c(0,1200),c(0,900))
  txt <- function(x,y,label,size=1,color=dark$ink,bold=FALSE,align=0)
    text(x,y,label,cex=size,col=color,font=if(bold) 2 else 1,adj=c(align,.5))
  rect(0,0,1200,900,col=dark$bg,border=NA)
  rect(0,888,1200,900,col=palette[1],border=NA)
  txt(72,831,"WHAT'S YOUR BIAS?",.93,palette[1],TRUE)
  txt(1128,831,'2024–25 REGULAR SEASON',.89,dark$muted,TRUE,1)
  txt(72,765,'Luka Dončić after the trade',2.55,dark$ink,TRUE)
  txt(72,710,'Nearly identical scoring. True shooting edged up.',1.18,dark$muted)
  reveal <- c(any(p$team_id[seq_len(through)] == 'espn:6'),
              any(p$team_id[seq_len(through)] == 'espn:13'))
  for(i in 1:2) {
    x <- 72 + 535*(i-1)
    s <- profiles[[i]]$stats
    rect(x,550,x+520,662,col=dark$panel,border=dark$line)
    label <- c('DALLAS','LAKERS')[i]
    txt(x+21,635,paste0(label,'  /  ',s$games_played,' GAMES'),.87,palette[i],TRUE)
    txt(x+21,586,if(reveal[i]) paste(prototype_value(s$points_per_game,'points_per_game'),'PPG') else 'Upcoming',1.48,dark$ink,TRUE)
    if(reveal[i]) txt(x+499,586,paste(prototype_value(s$ts_pct_approx,'ts_pct_approx'),'approx. TS%'),.91,dark$muted,FALSE,1)
  }
  x <- function(i) 122 + (i-1) * 975 / (n-1)
  ceiling <- max(60,10*ceiling(max(p$points)/10))
  y <- function(v) 194 + v * 263 / ceiling
  txt(72,504,'Points by observed appearance',1.19,dark$ink,TRUE)
  for(breakpoint in seq(0,ceiling,by=15)) {
    segments(x(1),y(breakpoint),x(n),y(breakpoint),col=dark$line)
    txt(104,y(breakpoint),breakpoint,.8,dark$muted,FALSE,1)
  }
  seam <- which(p$team_id == 'espn:13')[1] - .5
  segments(x(seam),y(0),x(seam),y(ceiling),col=dark$muted,lty=3)
  for(i in 1:2) {
    k <- which(seq_len(n) <= through & p$team_id == c('espn:6','espn:13')[i])
    if(length(k)) lines(x(k),y(p$points[k]),type='o',col=palette[i],lwd=2,pch=c(16,17)[i],cex=.75)
  }
  txt(x(1),169,'1',.8,dark$muted,FALSE,.5)
  txt(x(seam),169,'Dallas → Los Angeles',.81,dark$muted,FALSE,.5)
  txt(x(n),169,'50',.8,dark$muted,FALSE,.5)
  txt(72,112,'Source: SportsDataverse hoopR NBA archive · ESPN upstream',.85,dark$muted)
  txt(72,75,paste('Historical publication snapshot',substr(profiles[[3]]$manifest$source_snapshot_utc,1,10)),.8,dark$muted)
  txt(1128,75,sprintf('%s / %s observed games',through,n),.8,palette[1],TRUE,1)
  invisible(file)
}
