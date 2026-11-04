# Incremental research value and limitations

Updated **2026-11-04**: scoped retention and attributed derived-research rights
are recorded privately; automated/bulk rights remain unknown. The
[pilot checkpoint](pilot.md) stages one internally validated league Defense
aggregate. No player/game/defender-distance cohort is integrated. The table
below describes potential value from the **2026-11-01** capability inspection,
not completed research. References to pending research rights in that historical
assessment are superseded by the [current permission record](permissions.md).

| Analysis | Measurement category / evidence | Remaining requirement |
|---|---|---|
| Shot difficulty | Provider-estimated `p_exp` from the shooter's prior two-season filter profile; `l_exp` from league filter averages | Actual definitions/export schema, outcome reconciliation, coverage and research rights |
| Defensive proximity / pressure proxy | Observed provider filter categories; some individual links can be partial/manual | Verified shot linkage and missingness; buckets remain intervals; proximity does not establish responsibility or causal pressure |
| Dribble/touch effects | Shot-level categories where linked; aggregate dribbles/seconds per touch in other views | Preserve grain, distinguish category/rate from individual measurement, account for selective linkage |
| Player matchup comparisons | Provider time/frequency matrix and game/season summary interfaces | Verified native IDs and metric definitions; visible names alone are insufficient; no per-possession responsibility assignment |
| Opponent defensive comparisons | Opponent aggregate/filter summaries | Compatible exposure and shot definitions, roster/context controls; raw agreement may share NBA upstream and is not independent verification |
| Individual possession efficiency | General Possessions page supplies aggregate touches/time plus a possession denominator | No individual-possession Tracking ID feed established; cannot expand aggregates into our possessions |
| Lineup-adjusted shooting | Potentially derived from uniquely matched shots and existing certified five-player stints | Complete compatible shot/time/event evidence, unique interval linkage and permitted modeling; season/player aggregates cannot be assigned to lineups |
| Passing/rebounding annotations | Selected hand-recorded catch/shoot, passer/location, clock, wide-open and rebounder-location information | Per-field annotation availability, actual IDs/definitions and selection diagnostics; no full-season inference |

No new Tracking game, player, shot or lineup cohort has been certified. The
one-row league-defense inspection adds schema knowledge, not an individual
analytical sample. The empty bounded shot probe is unresolved; it supplies no
valid estimate of tracking coverage or recorded zero attempts.

After rights clarification, prioritize a small game/player-level pilot with
native identifiers and compatible outcomes before any broad export. Include
modern certified controls, unresolved shooting games, and the 2017–18/2018–19
definition transition. Confirm early 2013–14 availability at the actual unit;
a league aggregate record does not imply all games exist. Then acquire only
nonduplicate, permitted high-value historical scopes using hash checkpoints.

Report inclusion by season, player, team, game type and validation/link status.
Compare selected versus unselected canonical boxes/shots only when the source
scope and definitions justify that denominator. Record filter overlap, unknown
IDs, partial/manual links, annotations missing by field, ongoing seasons and
upstream definition changes separately. Missing tracking stays missing; a
blank annotation is not false and an empty query is not a recorded zero.

## R / DuckDB / targets / Quarto usage after permissioned staging

The CLI emits immutable Parquet plus DuckDB source tables. Its inputs are the
CSV, reviewed contract, permission evidence and frozen warehouse references;
each relevant dependency contributes to the import/method fingerprint. Repeat
imports verify artifact hashes and reuse results. Changed references/methods
create a preserved version and move the staging active pointer. Conflicting
source values are retained and excluded; exact repeats do not inflate counts.

Use these as explicit local file targets in a **separate optional** targets
pipeline. Do not add authenticated acquisition to the production offline DAG.
An ordinary R session can query the staging view with DBI or dbplyr:

```r
source('scripts/load.R')
con <- DBI::dbConnect(duckdb::duckdb(),
  dbdir = 'data/processed/pbpstats_tracking/staging.duckdb', read_only = TRUE)
tryCatch({
  active <- DBI::dbGetQuery(con, paste(
    'SELECT DISTINCT s.method_id FROM pbpstats_tracking_active a',
    'JOIN pbpstats_tracking_snapshots s USING(import_id)'))
  stopifnot(all(active$method_id == pbpstats_tracking_method()))
  data <- dplyr::tbl(con, 'pbpstats_tracking_research_values')
  # Keep at native observational_unit. No automatic event expansion or publication.
}, finally = DBI::dbDisconnect(con, shutdown = TRUE))
```

The research view requires confirmed modeling rights, unexpired retention,
valid identity/linkage, valid measurements and no conflicting version. League
aggregates have no game/player/event IDs. Provider estimates and categories
remain separately labeled. Refresh/reimport after a relevant dependency changes.

Quarto must check **derived-publication** permission and all provider conditions
before emitting any source-derived figure/table. The internal modeling view is
not a raw redistribution license; it contains private data and must not be
printed into public HTML or Git. No Tracking article/model has been generated.
