# Interface metadata only. This script does not request basketball observations.
source('scripts/load.R')
path <- 'data/processed/pbpstats_api_audit/openapi.json'
s <- jsonlite::read_json(path)
out <- 'docs/public_api'; dir.create(out, recursive = TRUE, showWarnings = FALSE)
resolve <- function(x) {
  if (!is.null(x[['$ref']])) return(s$components$schemas[[sub('^#/components/schemas/', '', x[['$ref']])]])
  if (length(x$allOf) == 1L) return(resolve(x$allOf[[1]]))
  x
}
endpoints <- parameters <- fields <- list()
for (p in names(s$paths)) for (method in intersect(names(s$paths[[p]]), c('get','post','put','patch','delete'))) {
  o <- s$paths[[p]][[method]]
  schema <- o$responses[['200']]$content[['application/json']]$schema
  endpoints[[length(endpoints)+1L]] <- data.frame(path=p,method=toupper(method),
    family=paste(unlist(o$tags),collapse=';'),response_schema=if(is.null(schema[['$ref']])) 'untyped_or_inline' else sub('^#/components/schemas/','',schema[['$ref']]),
    authentication_declared=length(o$security)>0L || length(s$security)>0L)
  for(q in o$parameters) {
    z<-resolve(q$schema)
    parameters[[length(parameters)+1L]]<-data.frame(path=p,name=q$name,location=q[['in']],required=isTRUE(q$required),
      type=if(is.null(z$type)) 'unspecified' else z$type,enum=paste(unlist(z$enum),collapse='|'),
      format=if(is.null(z$format)) '' else z$format,default=if(is.null(q$schema$default)) '' else as.character(q$schema$default))
  }
}
for(n in names(s$components$schemas)) for(k in names(s$components$schemas[[n]]$properties)) {
  x<-s$components$schemas[[n]];z<-x$properties[[k]]
  fields[[length(fields)+1L]]<-data.frame(schema=n,field=k,required=k%in%unlist(x$required),
    type=if(!is.null(z[['$ref']])) paste0('ref:',sub('^#/components/schemas/','',z[['$ref']])) else if(is.null(z$type)) 'unspecified' else z$type,
    item_schema=if(is.null(z$items[['$ref']])) '' else sub('^#/components/schemas/','',z$items[['$ref']]))
}
for(n in c('endpoints','parameters','fields')) utils::write.csv(do.call(rbind,get(n)),file.path(out,paste0(n,'.csv')),row.names=FALSE)
# A small independently compiled interface contract; no response data or source
# implementation is vendored. Runtime support deliberately stays single-game.
operations <- list()
for(pair in list(c('game_stats','/get-game-stats'),c('possessions','/get-possessions/{league}'))) {
  o<-s$paths[[pair[2]]]$get
  pars<-list()
  for(q in o$parameters) if(q[['in']]=='query') {
    z<-resolve(q$schema)
    pars[[q$name]]<-list(required=isTRUE(q$required),type=z$type,enum=z$enum,format=z$format)
  }
  operations[[pair[1]]]<-list(path=sub('{league}','nba',pair[2],fixed=TRUE),parameters=pars)
}
contract<-list(source='https://api.pbpstats.com/openapi.json',openapi=s$openapi,api_version=s$info$version,
  reviewed_on='2026-11-01',spec_sha256=file_sha256(path),operations=operations)
jsonlite::write_json(contract,'config/pbpstats_public_api_interface.json',auto_unbox=TRUE,pretty=TRUE,null='null')
current<-utils::read.csv('docs/phase4/current/reconstruction_completeness.csv')
shooting<-utils::read.csv('docs/phase4/current/shot_completeness.csv')
execution<-utils::read.csv('docs/execution_season_completeness.csv')
coverage<-merge(current[c('season','canonical_games','possession_games','lineup_games','fully_reconciled_games')],
  shooting[c('season','canonical_box_fga','validated_canonical_attempts')],by='season',all=TRUE)
coverage<-merge(coverage,execution[c('season','admitted_pbp_games')],by='season',all.x=TRUE)
coverage$api_scope<-ifelse(as.integer(substr(coverage$season,1,4))>=2000,
  'within_advertised_start_latest_availability_unverified','before_advertised_start')
coverage$api_season_completeness<-'not_established_by_documentation_or_small_probe'
utils::write.csv(coverage,file.path(out,'local_coverage_comparison.csv'),row.names=FALSE,na='')
cat(length(s$paths),'paths;',length(s$components$schemas),'schemas; interface metadata generated.\n')
