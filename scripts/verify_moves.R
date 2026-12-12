# Independent SQL recount of the private build. Freeze these regression controls to this edition.
source("scripts/load.R")
root <- Sys.getenv("WYB_MOVES","data/processed/moves-2024-25")
manifest <- jsonlite::read_json(file.path(root,"manifest.json"))
for (f in names(manifest$method_sha256))
  stopifnot(file_sha256(f)==manifest$method_sha256[[f]])
verify_moves <- function() {
  con <- DBI::dbConnect(duckdb::duckdb(shared_home=FALSE))
  on.exit(DBI::dbDisconnect(con,shutdown=TRUE))
  q <- function(sql) DBI::dbGetQuery(con,sql)
  for (n in names(manifest$tables_sha256)) {
    f <- file.path(root,paste0(n,".parquet"))
    stopifnot(file_sha256(f)==manifest$tables_sha256[[n]])
    DBI::dbExecute(con,paste("CREATE VIEW",DBI::dbQuoteIdentifier(con,n),
      "AS SELECT * FROM read_parquet(",DBI::dbQuoteString(con,f),")"))
    stopifnot(q(paste("SELECT count(*) n FROM",DBI::dbQuoteIdentifier(con,n)))$n==manifest$rows[[n]])
  }
  totals <- q("SELECT count(*) n,count(distinct (game_id,event_id)) keys_n,
    count(distinct game_id) games,sum(made::int) makes,count(move_family) labeled,
    sum(aligned) retained,sum(aligned and move_family is not null) retained_moves
    FROM shots WHERE competition='regular_season' AND season='2024-25'
      AND certification_status='certified' AND description IS NOT NULL")
  stopifnot(all(unlist(totals)==c(210371,210371,1179,98374,35521,209745,35418)),
    q("SELECT sum(fga) n FROM team_games")$n==219527,
    q("SELECT count(*) n FROM player_games WHERE covered AND NOT aligned")$n==60,
    q("SELECT count(*) n FROM shots WHERE (move_family IS NOT NULL) !=
      (cast(type_id as int) IN (132,147,130,144,145,125,138))")$n==0)
  for (tbl in c("player_moves","all_certified")) {
    check <- q(paste0("WITH counted AS (
      SELECT player_id,move_family,count(*) n,sum(made::int) m,sum(points_attempted*made::int) pts,
      count(distinct game_id) active FROM shots WHERE move_family IS NOT NULL ",
      if (tbl=="player_moves") "AND aligned " else "",
      "GROUP BY ALL)
      SELECT count(*) errors FROM counted FULL JOIN ",tbl," USING(player_id,move_family)
      WHERE coalesce(attempts,0) != coalesce(n,0) OR coalesce(makes,0) != coalesce(m,0)
      OR coalesce(points,0) != coalesce(pts,0) OR coalesce(active_games,0) != coalesce(active,0)
      OR (n>0 AND (abs(ppa-pts/n)>1e-10 OR abs(fg-m/n)>1e-10 OR ppa IS NULL OR fg IS NULL))
      OR (n IS NULL AND (fg IS NOT NULL OR ppa IS NOT NULL OR tier!='Withheld'))"))
    stopifnot(check$errors==0)
  }
  print(totals)
  print(q("SELECT move_family, count(*) n, sum(made::int) makes, sum(points) points
    FROM shots WHERE move_family IS NOT NULL GROUP BY ALL ORDER BY 1"))
  # Independent calculation from a separate NBA-derived summary, not a new identity bridge.
  db <- Sys.getenv("WYB_MOVES_DB","data/processed/nba.duckdb")
  warehouse <- DBI::dbConnect(duckdb::duckdb(shared_home=FALSE),dbdir=db,read_only=TRUE)
  on.exit(DBI::dbDisconnect(warehouse,shutdown=TRUE),add=TRUE)
  season <- DBI::dbGetQuery(warehouse,"SELECT count(*) players,
    sum(CAST(field_goal_attempts AS DOUBLE)) fga FROM boxscorelab_player_season_totals
    WHERE season='2024-25' AND validation_status='observed'")
  stopifnot(season$players==569,season$fga==q("SELECT sum(fga) total FROM team_games")$total)
  print(season)
  print(DBI::dbGetQuery(warehouse,"SELECT status,count(*) team_games,sum(provider_value) fga
    FROM boxscorelab_reconciliation WHERE season='2024-25' AND metric='fga' GROUP BY ALL ORDER BY 1"))
  exposure <- DBI::dbGetQuery(warehouse,"SELECT count(*) n,count(pe.possession_id) linked
    FROM research_shots s JOIN games g USING(game_id,season)
    LEFT JOIN possession_events pe USING(game_id,event_id)
    WHERE s.season='2024-25' AND competition='regular_season'")
  stopifnot(exposure$n==totals$n,exposure$linked==173794)
  print(exposure)
  message("Verified build hashes, cohort, identifiers, labels, player totals and rates.")
}
verify_moves()
