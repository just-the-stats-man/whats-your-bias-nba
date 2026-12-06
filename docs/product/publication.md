# Publication datasets v1.0.0

The builder reads a frozen DuckDB file with a read-only DBI connection or the corresponding frozen Parquet tables with Arrow. It writes a new private Parquet candidate plus a manifest. Use one consistent input snapshot and pass its recorded UTC timestamp. The manifest includes the input snapshot and latest admitted game dates, build time, schema and method version, input fingerprints, table counts, output SHA-256 hashes and a current-season presentation flag. Compare candidate freshness with the expected completed league schedule before any live presentation.

```powershell
Rscript scripts/build_publication.R parquet data/processed/execution_parquet data/processed/publication/sprint1-v1 2026-10-25T21:19:10Z
Rscript scripts/validate_publication.R data/processed/publication/sprint1-v1 data/processed/execution_parquet
```

Use a new output directory for each build. For DuckDB, supply `duckdb` and the frozen database path. The existing warehouse bootstrap and fixture targets can write to the database and are separate entry points.

| Relation | Key and meaning |
|---|---|
| `player_game` | Game and stable player ID. Includes recorded team, opponent, home flag, participation evidence and box metrics. |
| `team_game` | Game and team ID. Includes opponent, home flag, observed box and result. |
| `player_team_season` | Player, team, season and competition. Team assignment comes from each game box. |
| `player_season` | Player, season and competition. Combines all team stints from unique game rows. |
| `team_season` | Team, season and competition. Counts observed team games and results. |
| `player_career_history` | Player, season and competition. Chronological observed season summaries. The stint table supplies the corresponding teams. |
| `player_career` | Player and competition. Totals over the admitted game rows for the input snapshot. |
| `league_season_reference` | Reference ID and player. One combined regular-season summary per player, with eligibility flags. |
| `team_coverage`, `league_coverage` | Season and competition, with team ID for the team table. Inventory, admission and player/team box availability. |
| `schedule_coverage` | Inventory game ID. Includes source box and PBP availability, competition, date and admission evidence. |
| `players`, `team_identities`, `provenance` | Player ID, team ID plus season, and dataset ID respectively. Labels, revisions, source attribution, licenses and hashes. |

All tables carry `snapshot_utc`. Game rows link to box and schedule datasets. Aggregate provenance follows those rows through the matching grain and snapshot. Competition is explicit (`regular_season`, `playoffs`, `play_in`, `nba_cup_final`). The Cup final has a regular-season provider code and a distinct competition label. Stable player IDs survive trades. Keep career and season comparisons within the selected competition and snapshot. The NBA-native historical layer has different identifiers and overlapping rows, so it needs a separately scoped product.

## Metrics and coverage

Player games played count rows with positive minutes or another positive live box statistic. Explicit DNP and unresolved zero or empty rows remain visible with their own counts. Played rows retain zero values. For each stat, the aggregate reports games with a known value. If any played game lacks the stat, the aggregate and dependent rates are missing. Games with absent player rows cannot identify whether a particular player played. Inventory coverage and unknown-participation counts are therefore part of the interpretation.

| Metric | Definition |
|---|---|
| Counting metrics | Minutes, points, rebounds, assists, turnovers, FG and 3P and FT makes/attempts are sums over observed played games. |
| Per game | Aggregate count divided by played games. |
| Per 36 | 36 times the aggregate count divided by total minutes, for counting statistics other than minutes. |
| FG%, 3P%, FT% | The corresponding total makes divided by total attempts. |
| eFG% | (FGM + 0.5 × 3PM) / FGA. |
| Approximate TS% | Points / [2 × (FGA + 0.44 × FTA)]. The conventional coefficient approximates free-throw use. |
| Team results | Games, wins, losses, win percentage, points for/against, margin, per-game scoring/margin/assists/turnovers, shooting counts and rates. Team turnover fields retain their distinct source semantics and availability. |

Fractions are stored on their raw ratio scale. A missing input or a zero denominator yields a missing rate. Shooting percentages use summed components, including across trades and career windows. Box eligibility is independent of shot, possession and lineup certification. Provider-specific advanced rates remain in their source tables with original provenance and methodology. The v1 release layer excludes them.

The proposed descriptive cohort flag uses at least 500 observed regular-season minutes, fully known minutes for played rows and zero unknown participation rows. Metric flags additionally require a known rate and at least 100 FGA for FG%, eFG% and TS%, 50 3PA for 3P%, and 50 FTA for FT%. These are transparent product defaults for review, distinct from NBA leader qualification rules. The builder includes ineligible rows for audit. Age, position and role populations need verified fields and a separate method. Ability ratings and percentile calculations require later methodology approval.

The candidate directory holds licensed provider-derived data. Review source terms and attribution for the intended distribution, and publish only the selected outputs and their supporting methodology. Restricted Tracking artifacts are outside the builder inputs.
