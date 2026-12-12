testthat::test_that("only corroborated code-label pairs enter the primary cohort", {
  x <- classify_moves(c(132,147,130,144,145,125,138,94,150,92,91,132,132,NA,92),
    c("Step Back Jump Shot","Step Back Bank Jump Shot","Floating Jump Shot",
      "Driving Floating Jump Shot","Driving Floating Bank Jump Shot",
      "Layup Shot Putback","Putback Dunk Shot","Tip Shot","Tip Dunk Shot",
      "Jump Shot","No Shot (Default Shot)","Floating Jump Shot","Step Back Jump Shot",NA,"Jump Shot"),
    c("step-back shot", NA, "jumper","floating","bank","put back","dunk",NA,NA,
      "floater",NA,NA,"putback",NA,"runner"))
  testthat::expect_equal(x$move_family,c(rep(move_families(),c(2,3,2)),rep(NA_character_,8)))
  testthat::expect_equal(x$evidence_status[8:15],c("ambiguous_tip","ambiguous_tip","text_only",
    "unknown_type","code_label_conflict","conflicting_text","unknown_type","ambiguous_runner"))
  testthat::expect_equal(move_text_signal(c("stepback","put-back","floating step back","tipping")),
                         c("Stepback","Putback","multiple",NA))
})

testthat::test_that("attempt keys, PBP identity, totals and outcomes fail closed", {
  s <- data.frame(game_id="g",event_id=1,player_id="a",pbp_player="a",team_id="t",pbp_team="t",
    certification_status="certified",points_attempted=2,made=TRUE,
    canonical_event_dataset_id="d",pbp_dataset="d")
  control <- list(n=1,games=1,makes=1)
  testthat::expect_silent(move_validate_events(s,control))
  testthat::expect_error(move_validate_events(rbind(s,s),control),"duplicate")
  testthat::expect_error(move_validate_events(transform(s,pbp_player="b"),control))
  testthat::expect_error(move_validate_events(transform(s,points_attempted=1),control))
  testthat::expect_error(move_validate_events(transform(s,made=NA),control))
  testthat::expect_error(move_validate_events(s,list(n=2,games=1,makes=1)))
})

testthat::test_that("uncovered, discordant and observed zero are distinct", {
  box <- data.frame(game_id=c("g","g","h"),player_id=c("a","b","a"),fga=c(2,0,3),
                    fgm=0,fg3a=0,fg3m=0)
  s <- data.frame(game_id="g",player_id="a",points_attempted=2,made=FALSE,
                  move_family=NA_character_,evidence_status="outside_scope")
  keys <- c("game_id","player_id")
  x <- move_box_check(box,s,keys)
  testthat::expect_equal(x$cert_fga,c(1,0,NA))
  testthat::expect_equal(x$aligned,c(FALSE,TRUE,FALSE))
  testthat::expect_error(move_box_check(box,transform(s,player_id="z"),keys),"Unmatched")
  testthat::expect_error(move_box_check(rbind(box,box),s,keys),"duplicate")
})
