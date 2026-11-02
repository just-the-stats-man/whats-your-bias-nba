# Default is preparation only. Live flag is for the small documented public GET
# diagnostic requested by the user, not bulk/retention/publication authorization.
source('scripts/load.R')
folder <- 'data/processed/pbpstats_api_audit'; dir.create(folder, recursive = TRUE, showWarnings = FALSE)
plan_path <- file.path(folder, 'live_plan.rds')
if (!file.exists(plan_path)) {
  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = 'data/processed/nba.duckdb', read_only = TRUE)
  tryCatch({
    cases <- list()
    for (season in c('2001-02','2015-16')) {
      z <- DBI::dbGetQuery(con, "SELECT g.game_id,g.season,CAST(g.game_date AS VARCHAR) game_date,
        g.home_team_id,g.away_team_id,g.home_score,g.away_score,l.nba_game_id,
        r.possessions_status,r.lineups_status FROM games g JOIN historical_game_links l ON g.game_id=l.espn_game_id
        JOIN reconstruction_status r USING(game_id) WHERE g.season=?
        AND (r.possessions_status!='reconciled' OR r.lineups_status!='reconciled')
        AND EXISTS(SELECT 1 FROM pbp_events e WHERE e.game_id=g.game_id)
        ORDER BY g.game_date,g.game_id LIMIT 1", params = list(season))
      stopifnot(nrow(z)==1L);cases[[season]]<-z
    }
    control <- readRDS('data/processed/phase5/reference_probe.rds')$games$canonical_id
    z <- DBI::dbGetQuery(con, "SELECT g.game_id,g.season,CAST(g.game_date AS VARCHAR) game_date,
      g.home_team_id,g.away_team_id,g.home_score,g.away_score,l.nba_game_id,
      r.possessions_status,r.lineups_status FROM games g JOIN historical_game_links l ON g.game_id=l.espn_game_id
      JOIN reconstruction_status r USING(game_id) WHERE g.game_id=?",params=list(control))
    stopifnot(nrow(z)==1L);cases[['2023-24']]<-z
    cases<-do.call(rbind,cases);rownames(cases)<-NULL
    cases$native_game_id<-sub('^nba:','',cases$nba_game_id)
    team<-utils::read.csv('config/team_crosswalk.csv',colClasses='character')
    cases$native_home_team<-team$nba_id[match(sub('^espn:','',cases$home_team_id),team$espn_id)]
    cases$native_away_team<-team$nba_id[match(sub('^espn:','',cases$away_team_id),team$espn_id)]
    stopifnot(!anyNA(cases$native_home_team),!anyNA(cases$native_away_team),!anyDuplicated(cases$native_game_id))
    requests<-lapply(cases$native_game_id,function(id)list(endpoint='game_stats',params=list(GameId=id,Type='Lineup')))
    last<-cases[nrow(cases),]
    requests[[4]]<-list(endpoint='possessions',params=list(Season=last$season,SeasonType='Playoffs',
      TeamId=last$native_home_team,FromDate=last$game_date,ToDate=last$game_date,OffDef='Offense'))
    # Control is the reviewed postseason game pinned by the Phase 5 reference probe.
    stopifnot(DBI::dbGetQuery(con,'SELECT season_type FROM games WHERE game_id=?',params=list(last$game_id))$season_type==3L)
    plan<-list(provider='pbpstats_public_api',enabled=TRUE,plan_id='public-api-2026-11-01-diagnostic-v1',
      access_basis='documented_small_public_GET',expires_at=format(Sys.time()+3600,'%Y-%m-%dT%H:%M:%SZ',tz='UTC'),
      max_requests=4L,min_interval_seconds=5,max_response_bytes=2000000,persistent_cache=FALSE,
      game_ids=cases$native_game_id,requests=requests)
    saveRDS(list(plan=plan,cases=cases,baseline_input_fingerprint=digest::digest(DBI::dbGetQuery(con,'SELECT dataset_id,sha256 FROM datasets ORDER BY dataset_id'),algo='sha256')),
      plan_path)
    utils::write.csv(cases,file.path(folder,'probe_cases.csv'),row.names=FALSE)
  },finally=DBI::dbDisconnect(con,shutdown=TRUE))
}
saved<-readRDS(plan_path)
if (!'--live-documented-probe'%in%commandArgs(trailingOnly=TRUE)) {
  cat('Prepared',length(saved$plan$requests),'requests for three local comparison cases. Zero basketball-data API calls.\n')
  quit(status=0)
}
client<-pbpstats_public_api_client(saved$plan)
result_path<-file.path(folder,'live_diagnostics.rds')
results<-if(file.exists(result_path))readRDS(result_path) else list()
for(i in seq_along(saved$plan$requests)) {
  if(!is.null(results[[as.character(i)]]))next
  q<-saved$plan$requests[[i]]
  outcome<-tryCatch({
    response<-pbpstats_public_api_get(client,q$endpoint,q$params)
    identity<-NA;missing<-character();mismatches<-character()
    if(q$endpoint=='game_stats') {
      local<-saved$cases[match(q$params$GameId,saved$cases$native_game_id),];p<-response$payload
      identity<-identical(p$home_team_id,local$native_home_team) && identical(p$away_team_id,local$native_away_team) &&
        identical(substr(p$date,1,10),local$game_date) && identical(p$season,local$season)
      expected<-c(Home=local$home_score,Away=local$away_score)
      # Only score-agreement diagnostics are persisted. API sports values/rows
      # remain in memory; no certification or independent verification claimed.
      for(side in names(expected)) {
        value<-p$team_results[[side]]$FullGame$Points
        if(is.null(value)) missing<-c(missing,paste0(side,':Points')) else if(value!=expected[[side]]) mismatches<-c(mismatches,paste0(side,':Points'))
      }
    }
    list(request=q,receipt=response$receipt,validation=response$validation,
      matched_local_identity=identity,missing_benchmark_fields=missing,score_disagreement_fields=mismatches,
      raw_response_persisted=FALSE,canonical_rows_added=0L)
  },error=function(e)list(request=q,status='failed_or_blocked',message=conditionMessage(e),raw_response_persisted=FALSE,canonical_rows_added=0L))
  results[[as.character(i)]]<-outcome;saveRDS(results,result_path)
  cat('Probe',i,q$endpoint,if(is.null(outcome$status))'interface subset validated' else outcome$status,'\n')
}
summary<-do.call(rbind,lapply(seq_along(results),function(i){x<-results[[i]];data.frame(probe=i,endpoint=x$request$endpoint,
  status=if(is.null(x$status))'interface_subset_validated' else x$status,
  returned_records=if(is.null(x$validation$returned_records))NA_integer_ else x$validation$returned_records,
  completeness=if(is.null(x$validation$completeness))'' else x$validation$completeness,
  matched_local_identity=if(is.null(x$matched_local_identity))NA else x$matched_local_identity,
  score_disagreement_fields=paste(x$score_disagreement_fields,collapse=';'),raw_response_persisted=FALSE,canonical_rows_added=0L)}))
utils::write.csv(summary,file.path(folder,'live_diagnostics.csv'),row.names=FALSE,na='')
print(summary)
