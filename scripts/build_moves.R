# From repository root with the expanded warehouse, never the fixture targets.
source("scripts/load.R")
args <- commandArgs(trailingOnly=TRUE)
if (length(args)>2) stop("Usage: Rscript scripts/build_moves.R [WAREHOUSE [NEW_DIRECTORY]]")
db <- if (length(args)) args[1] else "data/processed/nba.duckdb"
out <- if (length(args)>1) args[2] else "data/processed/moves-2024-25"
if (file.exists(out)) stop("Choose a new output directory to preserve the previous build")
snapshot <- file.info(db)[c("size","mtime")]
message("Reading certified events and checking identities")
m <- build_move_cohort(read_move_cohort(db))
stopifnot(identical(snapshot,file.info(db)[c("size","mtime")]))
s <- m$shots
m$league <- move_coverage(m$team_games)
m$teams <- move_coverage(m$team_games,c("team_id","abbreviation"))
m$games <- move_coverage(m$team_games,c("game_id","game_date"))
m$families <- s |>
  dplyr::filter(!is.na(move_family)) |>
  dplyr::group_by(move_family) |>
  dplyr::summarise(attempts=dplyr::n(),makes=sum(made),points=sum(points),
    games=dplyr::n_distinct(game_id), players=dplyr::n_distinct(player_id),
    with_text=sum(evidence_status=="structured_and_text"),aligned_n=sum(aligned),
    linked=sum(linked_text_available),agree=sum(linked_text_available & linked_signal==move_family,na.rm=TRUE),
    .groups="drop")
m$labels <- dplyr::count(s,type_id,event_type,move_family,evidence_status,points_attempted,made,aligned)
summarize_players <- function(strict) {
  message(if (strict) "Estimating on reconciled player-games" else "Checking all certified attempts")
  stats <- move_summary(s,m$player_games,strict)
  grid <- dplyr::cross_join(m$participation,data.frame(move_family=move_families()))
  z <- dplyr::left_join(grid,stats,by=c("player_id","name","move_family"))
  z$tier[z$played==0] <- "Withheld"
  z$decision[z$played==0] <- "no observed appearance"
  z$season <- "2024-25"
  z$competition <- "regular_season"
  publication_assert_key(z,c("player_id","move_family"),"player moves")
  keep <- !is.na(s$move_family) & (!strict | s$aligned)
  stopifnot(sum(z$attempts,na.rm=TRUE)==sum(keep),
    sum(z$makes,na.rm=TRUE)==sum(s$made[keep]),
    sum(z$points,na.rm=TRUE)==sum(s$points[keep]),
    all(is.na(z$attempts) | z$attempts==z$makes+z$misses),
    !any(z$tier!="Withheld" & (z$attempts<25 | is.na(z$usage_pct))))
  z
}
m$player_moves <- summarize_players(TRUE)
m$all_certified <- summarize_players(FALSE)
m$arsenals <- m$player_moves |>
  dplyr::group_by(player_id,name) |>
  dplyr::summarise(earned=sum(tier!="Withheld"),passive_status="unassessed",
    card=ifelse(earned>0,"Move candidate",ifelse(any(rankable %in% TRUE),"Normal","Unassessed")),
    .groups="drop")
stopifnot(sum(m$families$attempts)==m$league$identified,
          sum(m$games$certified)==nrow(s),sum(m$teams$certified)==nrow(s))
dir.create(dirname(out),recursive=TRUE,showWarnings=FALSE)
stage <- tempfile("move-build-",tmpdir=dirname(out))
stopifnot(dir.create(stage))
files <- vapply(names(m), function(n) {
  path <- file.path(stage,paste0(n,".parquet"))
  arrow::write_parquet(m[[n]],path)
  stopifnot(arrow::ParquetFileReader$create(path)$num_rows==nrow(m[[n]]))
  file_sha256(path)
},character(1))
methods <- c("R/analysis/move_cohort.R","R/analysis/move_evidence.R","R/analysis/publication.R",
             "scripts/build_moves.R","renv.lock")
manifest <- list(version="moves-v1",season="2024-25",competition="regular_season",
  distribution="private research",source_bytes=snapshot$size,
  source_mtime_utc=format(snapshot$mtime,"%Y-%m-%dT%H:%M:%SZ",tz="UTC"),
  built_utc=format(Sys.time(),"%Y-%m-%dT%H:%M:%SZ",tz="UTC"),
  method_sha256=as.list(vapply(methods,file_sha256,character(1))),
  tables_sha256=as.list(files),rows=as.list(vapply(m,nrow,integer(1))))
jsonlite::write_json(manifest,file.path(stage,"manifest.json"),auto_unbox=TRUE,pretty=TRUE)
# Release Arrow file handles before renaming the directory on Windows.
invisible(gc())
for (retry in 1:5) {
  if (file.exists(out)) stop("Output already exists")
  promoted <- suppressWarnings(file.rename(stage,out))
  if (promoted) break
  Sys.sleep(1)
}
if (!promoted) stop("Could not promote verified build from ",stage)
print(m$league)
print(m$families)
print(table(m$player_moves$move_family,m$player_moves$tier))
message("Private Parquet build complete at ",out)
