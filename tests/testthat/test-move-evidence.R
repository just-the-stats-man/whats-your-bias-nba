testthat::test_that("intervals, unsupported denominators and midranks behave at boundaries", {
  w <- move_wilson(c(0,1,5,0),c(1,1,10,0))
  testthat::expect_equal(w$fg_high[1],.79345,tolerance=.0001)
  testthat::expect_equal(w$fg_low[2],.20655,tolerance=.0001)
  testthat::expect_equal(w$fg_low[3],.23659,tolerance=.0001)
  testthat::expect_true(all(is.na(w[4,])))
  testthat::expect_true(all(is.na(move_percentile(1:29,rep(TRUE,29)))))
  testthat::expect_equal(move_percentile(rep(.1,30),rep(TRUE,30)),rep(.5,30))
  testthat::expect_equal(move_rank_bound(1:30,1:30,rep(TRUE,30)),30:1)
  testthat::expect_equal(move_rank_bound(rep(0,30),rep(1,30),rep(TRUE,30),TRUE),rep(30L,30))
})

testthat::test_that("peer calculation excludes shooter, respects value, pools and backs off", {
  x <- data.frame(player_id=c("a","a","b","b","c","b"),move_family="Stepback",
    points_attempted=c(2,2,2,2,2,3),distance_ft=c(9,9,8,9,14,24),
    made=c(TRUE,TRUE,FALSE,TRUE,FALSE,TRUE))
  z <- move_compare(x,prior=2,min_reference=2)
  testthat::expect_equal(z$expected[1],1)
  testthat::expect_equal(z$pooled[1],1.5)
  testthat::expect_equal(z$expected[5],1.5)
  testthat::expect_true(z$fallback[5])
  testthat::expect_true(is.na(z$expected[6]))
  testthat::expect_equal(move_compare(x,prior=0,min_reference=2)$pooled[1],2)
})

testthat::test_that("evidence gates never promote by volume or fame alone", {
  testthat::expect_equal(move_tier(c(100,65,40,25),c(35,25,18,12),c(15,10,6,4),
    c(.95,.8,.65,.5),.9,.9,c(.2,.24,.3,.37),c(.03,0,-.025,-.05),.25),
    c("Signature","Core","Utility","Minor Utility"))
  testthat::expect_equal(move_tier(c(24,rep(150,8)),c(40,11,rep(40,7)),
    c(20,20,3,rep(20,6)),c(.99,.99,.99,.49,rep(.99,5)),c(rep(1,4),.899,rep(1,4)),
    c(rep(1,5),.89,1,1,1),c(rep(.15,6),.38,.15,.15),c(rep(.3,7),NA,.3),
    c(rep(.1,8),.26)), rep("Withheld",9))
  testthat::expect_equal(move_tier(300,50,20,.99,.95,.95,.1,-.051,.1),"Withheld")
})

testthat::test_that("matched minutes, zero moves, absent games and PPA remain distinct", {
  p <- data.frame(player_id=c("p","p","p","q","r"),name=c("P","P","P","Q","R"),
    game_id=c("1","2","3","1","3"),game_date=c(1,2,3,1,3),minutes=c(18,18,30,0,12),
    covered=c(TRUE,TRUE,FALSE,TRUE,FALSE),aligned=c(TRUE,TRUE,FALSE,FALSE,FALSE),
    fga=c(2,0,4,2,2),cert_fga=c(2,0,NA,1,NA),identified=c(2,0,NA,1,NA),tips=0,unknown=0)
  s <- data.frame(player_id=c("p","p","q"),game_id="1",move_family="Stepback",
    points_attempted=c(3,2,2),made=c(TRUE,FALSE,FALSE),points=c(3,0,0),
    distance_ft=c(25,14,12),aligned=c(TRUE,TRUE,FALSE))
  x <- move_summary(s,p)
  a <- subset(x,player_id=="p" & move_family=="Stepback")
  testthat::expect_equal(c(a$per_game,a$per36,a$usage,a$fg,a$ppa,a$misses),c(1,2,1,.5,1.5,1))
  testthat::expect_equal(c(a$usage_floor,a$usage_ceiling),c(1/3,1))
  b <- subset(x,player_id=="p" & move_family=="Floater")
  testthat::expect_true(b$attempts==0 && is.na(b$fg) && is.na(b$ppa))
  testthat::expect_true(all(is.na(x$attempts[x$player_id!="p"])))
  testthat::expect_true(all(x$tier=="Withheld"))
  all_rows <- move_summary(s,p,FALSE)
  q <- subset(all_rows,player_id=="q" & move_family=="Stepback")
  testthat::expect_true(q$attempts==1 && is.na(q$per36) && is.na(q$cluster_se))
})
