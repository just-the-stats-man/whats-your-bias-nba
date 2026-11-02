withr::local_dir(Sys.getenv('WYB_ROOT'))

# Synthetic payloads only; no provider response is redistributed as a fixture.
api_test_payload <- function() {
  row <- list(EntityId='10-11-2-3-4',SecondsPlayed=60,FG2A=2L,FG2M=1L,FG3A=1L,FG3M=0L,Points=2L,OffPoss=3L,DefPoss=3L)
  away <- row; away$EntityId <- '20-21-22-23-24'
  list(stats=list(Home=list(FullGame=list(row)),Away=list(FullGame=list(away))),
    team_results=list(Home=list(FullGame=row),Away=list(FullGame=away)),
    home_team_id='1610612747',away_team_id='1610612743',date='2023-10-24',league='nba',season='2023-24',season_type='Regular Season')
}
api_test_plan <- function() list(provider='pbpstats_public_api',enabled=TRUE,plan_id='synthetic-offline-plan',
  access_basis='documented_small_public_GET',expires_at='2030-01-02T00:00:00Z',max_requests=2L,
  min_interval_seconds=5,max_response_bytes=1000000,persistent_cache=FALSE,
  game_ids=c('0022300001','0022300002'),requests=list(
    list(endpoint='game_stats',params=list(GameId='0022300001',Type='Lineup')),
    list(endpoint='game_stats',params=list(GameId='0022300002',Type='Lineup'))))
api_test_client <- function(folder,plan=api_test_plan(),transport=function(...)list(status=200L,body=as.character(jsonlite::toJSON(api_test_payload(),auto_unbox=TRUE,null='null'))),wait=function(x)NULL) {
  pbpstats_public_api_client(plan,file.path(folder,'control'),file.path(folder,'private_cache'),
    transport=transport,now=function()as.POSIXct('2030-01-01 00:00:00',tz='UTC'),wait=wait)
}

testthat::test_that('Only documented typed, single-game public requests can be built', {
  q <- pbpstats_api_request('game_stats',list(Type='Lineup',GameId='0022300001'))
  testthat::expect_identical(q,pbpstats_api_request('game_stats',list(GameId='0022300001',Type='Lineup')))
  testthat::expect_equal(q$params$GameId,'0022300001')
  testthat::expect_error(pbpstats_api_request('tracking',list(GameId='0022300001')),'Unsupported')
  testthat::expect_error(pbpstats_api_request('game_stats',list(GameId='0022300001',Type='Team')),'enum')
  testthat::expect_error(pbpstats_api_request('game_stats',list(GameId=22300001,Type='Lineup')),'type')
  testthat::expect_error(pbpstats_api_request('game_stats',list(GameId='22300001',Type='Lineup')),'ten-digit')
  testthat::expect_error(pbpstats_api_request('game_stats',list(GameId='0022300001',Type='Lineup',api_key='synthetic')),'Unsupported')
  p <- list(Season='2023-24',SeasonType='Regular Season',TeamId='1610612747',OffDef='Offense')
  testthat::expect_error(pbpstats_api_request('possessions',p),'one explicit date')
  p$FromDate <- p$ToDate <- '2023-10-24'
  testthat::expect_equal(pbpstats_api_request('possessions',p)$path,'/get-possessions/nba')
  p$ToDate <- '2023-10-25';testthat::expect_error(pbpstats_api_request('possessions',p),'one explicit date')
  testthat::expect_identical(pbpstats_api_lineup('10-11-2-3-4'),c('10','11','2','3','4'))
  testthat::expect_null(pbpstats_api_lineup('2-3-4-10-11'))
  testthat::expect_null(pbpstats_api_lineup('10-11-2-3-3'))
})

testthat::test_that('Opt-in, exact scopes, global pacing and failed-attempt budgets are enforced', {
  folder <- withr::local_tempdir();calls<-0L;delays<-numeric()
  transport <- function(url,params,max_bytes) {calls<<-calls+1L;testthat::expect_identical(url,'https://api.pbpstats.com/get-game-stats');list(status=200L,body=as.character(jsonlite::toJSON(api_test_payload(),auto_unbox=TRUE)))}
  client <- api_test_client(folder,transport=transport,wait=function(x)delays<<-c(delays,x))
  disabled <- client;disabled$plan<-NULL
  testthat::expect_error(pbpstats_public_api_get(disabled,'game_stats',list(GameId='0022300001',Type='Lineup')),'bounded')
  testthat::expect_false(dir.exists(file.path(folder,'control')))
  testthat::expect_error(pbpstats_public_api_get(client,'game_stats',list(GameId='0022300001',Type='Player')),'exact approved scope')
  a<-pbpstats_public_api_get(client,'game_stats',list(GameId='0022300001',Type='Lineup'))
  b<-pbpstats_public_api_get(client,'game_stats',list(Type='Lineup',GameId='0022300001'))
  testthat::expect_false(a$reused);testthat::expect_true(b$reused);testthat::expect_equal(calls,1L)
  testthat::expect_false(dir.exists(file.path(folder,'private_cache')))
  pbpstats_public_api_get(client,'game_stats',list(GameId='0022300002',Type='Lineup'))
  testthat::expect_equal(delays,5)
  client$memory<-new.env(parent=emptyenv())
  testthat::expect_error(pbpstats_public_api_get(client,'game_stats',list(GameId='0022300001',Type='Lineup')),'cap exhausted')
  changed<-client;changed$plan$max_requests<-3L
  testthat::expect_error(pbpstats_public_api_get(changed,'game_stats',list(GameId='0022300001',Type='Lineup')),'Plan ID changed')
  testthat::expect_false(a$receipt$independent)
  testthat::expect_equal(a$receipt$retention,'unverified_memory_only')
  testthat::expect_equal(a$receipt$publication_permission,'unverified')
})

testthat::test_that('Redirects, cooldowns, transport errors and oversized responses never auto-retry', {
  folder<-withr::local_tempdir();client<-api_test_client(folder,transport=function(...)list(status=429L,body='private synthetic error',retry_after='120'))
  testthat::expect_error(pbpstats_public_api_get(client,'game_stats',list(GameId='0022300001',Type='Lineup')),'non-success')
  testthat::expect_error(pbpstats_public_api_get(client,'game_stats',list(GameId='0022300002',Type='Lineup')),'cooldown')
  folder2<-withr::local_tempdir();bad<-api_test_client(folder2,transport=function(...)stop('SYNTHETIC_SECRET'))
  e<-tryCatch(pbpstats_public_api_get(bad,'game_stats',list(GameId='0022300001',Type='Lineup')),error=identity)
  testthat::expect_match(conditionMessage(e),'transport failed');testthat::expect_false(grepl('SYNTHETIC_SECRET',conditionMessage(e)))
  folder3<-withr::local_tempdir();bad<-api_test_client(folder3,transport=function(...)list(status=302L,body='redirect to tracking'))
  testthat::expect_error(pbpstats_public_api_get(bad,'game_stats',list(GameId='0022300001',Type='Lineup')),'non-success')
  folder4<-withr::local_tempdir();bad<-api_test_client(folder4,transport=function(...)list(status=200L,body=raw(1000001)))
  testthat::expect_error(pbpstats_public_api_get(bad,'game_stats',list(GameId='0022300001',Type='Lineup')),'byte limit')
})

testthat::test_that('Schema drift, invalid lineups and provider cap boundaries stay explicit', {
  r<-pbpstats_api_request('game_stats',list(GameId='0022300001',Type='Lineup'));p<-api_test_payload()
  testthat::expect_equal(pbpstats_api_validate(p,r,'0022300001')$completeness,'single_game_aggregate_not_stint_sequence')
  p$stats$Home$FullGame[[1]]$EntityId<-'1-2-3-4'
  testthat::expect_error(pbpstats_api_validate(p,r,'0022300001'),'five-player')
  p<-api_test_payload();p$stats$Home$FullGame[[1]]$FG2M<-3L
  testthat::expect_error(pbpstats_api_validate(p,r,'0022300001'),'shooting identity')
  testthat::expect_error(pbpstats_api_validate(list(),r,'0022300001'),'envelope')
  q<-pbpstats_api_request('possessions',list(Season='2023-24',SeasonType='Regular Season',TeamId='1610612747',FromDate='2023-10-24',ToDate='2023-10-24',OffDef='Offense'))
  p<-list(possessions=list(),player_results=list(),team_results=list())
  testthat::expect_equal(pbpstats_api_validate(p,q,'0022300001')$completeness,'empty_query_unresolved')
  row<-list(GameId='0022300001',GameDate='2023-10-24',Period=1L,StartTime='12:00',EndTime='11:30',Events='synthetic only',StartType='OffDeadball',FG2A=0L,FG2M=0L,FG3A=0L,FG3M=0L,Turnovers=1L,OffensiveRebounds=0L)
  p$possessions<-list(row)
  testthat::expect_equal(pbpstats_api_validate(p,q,'0022300001')$completeness,'below_cap_not_proof_of_complete_game')
  p$possessions<-rep(list(row),500)
  testthat::expect_equal(pbpstats_api_validate(p,q,'0022300001')$completeness,'cap_boundary_or_truncated')
  testthat::expect_error(pbpstats_api_validate(p,q,'0022300002'),'outside the approved game')
})

testthat::test_that('Persistent raw caching needs separate written rights and verifies hashes', {
  folder<-withr::local_tempdir();plan<-api_test_plan();plan$persistent_cache<-TRUE
  c<-api_test_client(folder,plan)
  testthat::expect_error(pbpstats_public_api_get(c,'game_stats',list(GameId='0022300001',Type='Lineup')),'retention evidence')
  proof<-file.path(folder,'synthetic_permission.txt');writeLines('SYNTHETIC OFFLINE ONLY: no actual provider rights',proof)
  plan$cache_permission<-list(local_retention=TRUE,expires_at='2030-01-03T00:00:00Z',evidence_path=proof,evidence_sha256=file_sha256(proof))
  c<-api_test_client(folder,plan);a<-pbpstats_public_api_get(c,'game_stats',list(GameId='0022300001',Type='Lineup'))
  testthat::expect_equal(file_sha256(a$receipt$raw_path),a$receipt$sha256)
  fresh<-api_test_client(folder,plan,transport=function(...)stop('Must not request on cache hit'))
  b<-pbpstats_public_api_get(fresh,'game_stats',list(GameId='0022300001',Type='Lineup'))
  testthat::expect_true(b$reused);testthat::expect_identical(b$payload,a$payload)
  writeLines('corrupt cached body',a$receipt$raw_path)
  fresh$memory<-new.env(parent=emptyenv())
  testthat::expect_error(pbpstats_public_api_get(fresh,'game_stats',list(GameId='0022300001',Type='Lineup')),'response hash mismatch')
  writeLines('changed evidence',proof)
  testthat::expect_error(pbpstats_public_api_get(fresh,'game_stats',list(GameId='0022300001',Type='Lineup')),'retention evidence')
})
