# Evidence-based moves · regular season 2024–25

Start with the [prototype arsenals](arsenals.md), [research report source](../../articles/player-moves.qmd), [basketball story](stepbacks.md), [classification and project history](definitions.md) or [next data priorities](next-data.md).

## Rebuild from the repository root

Use the existing R 4.6 environment and locked packages, Quarto and the [expanded Phase 4 warehouse](../phase4/runbook.md). A public clone has only fixtures. It can run the tests but cannot reproduce a season without that local input. Do not run the sample warehouse targets against production. This independent read-only consumer needs neither reconstruction nor paid data.

```sh
Rscript scripts/test.R
Rscript scripts/build_moves.R
Rscript scripts/verify_moves.R
quarto render articles/player-moves.qmd
```

Default input is `data/processed/nba.duckdb`. Default output is `data/processed/moves-2024-25`. To keep another snapshot, supply the database path and a **new** output directory to the builder. Set `WYB_MOVES` to that directory for verification and rendering. When using another database path, set `WYB_MOVES_DB` to it for verification. The verifier also sums the validated NBA Stats-derived player totals from [BoxScore Lab, boxscorelab.com](https://boxscorelab.com/downloads/), data through October 25, 2026, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). All Parquet tables, the manifest and rendered HTML stay local. The recorded database mtime is a snapshot label. The manifest also fingerprints methods and output files. Publication of raw provider material is outside this workflow. See [credits](definitions.md#source-credit).

| Private table | Unit and interpretation |
|---|---|
| shots | All certified attempts. Null family has a reason. Use aligned for the stricter analysis. |
| team_games, player_games | Admitted boxes and observed appearances with coverage, discrepancies and source keys. Only player-games matching all four shooting totals enter primary player estimates. |
| participation | Recorded player IDs, including DNP-only and unclear records. |
| league, teams, games | Coverage and classification counts. Certified counts describe the size of the available dataset. An uncovered game contributes zero **records** and has undefined classified share. |
| exclusions, failed_checks | Noncertified candidate counts by game and reason, and failed shooting checks by side and metric. Do not append candidates. |
| labels, families | PBP code and evidence audit, and observed family totals with reference concordance. |
| player_moves, all_certified | One row per box player × family across team stints, primary and sensitivity respectively. Both carry raw measures, estimates and tier decision. Use player_id, never display name, for joins. |
| arsenals | Player-level candidate counts and Normal/Unassessed distinction within this narrow study. Passive effects unassessed. |

## Provisional eligibility v1

Measure use as attempts divided by all certified FGA in included player-games, including shots outside the three families. The comparison pool requires ≥30 included appearances, ≥250 included FGA, ≥90% of observed appearances and ≥90% of box FGA represented. Coverage is based on represented **box** counts so opposing attribution errors cannot inflate it. Calculate midrank percentiles separately by family across this pool including zero users. Require ≥30 peers in the pool. A player's percentile is (average ascending rank − 0.5) / pool size. This is a workload-qualified use rank. No efficiency leaderboard is implied.

Apply the first passing row from the top. Each row also requires membership in that pool and ≤25% of the move's attempts concentrated in any one game. Split included appearances in date order, first floor(G/2) versus remainder. Active games have ≥1 family attempt.

| Award | Attempts ≥ | Active games ≥ | Active in each half ≥ | Usage percentile ≥ | 95% FG interval width ≤ | Pooled surplus ≥ |
|---|---:|---:|---:|---:|---:|---:|
| Signature | 100 | 35 | 15 | 95th | .20 | +.030 |
| Core | 65 | 25 | 10 | 80th | .24 | .000 |
| Utility | 40 | 18 | 6 | 65th | .30 | −.025 |
| Minor Utility | 25 | 12 | 4 | 50th | .37 | −.050 |

Surplus is points per attempt above the shooter-excluded comparison at the player's family, value and distance mix after shrinking each cell toward its comparison with weight 20. See the [report](../../articles/player-moves.qmd) for equations and sensitivity. The width screen uses the Wilson interval as a rough precision check. Game spread measures recurrence, not consistency in finishing. A missing comparison cannot pass. The decision column gives the first failed base gate. A qualifying player without any earned move receives a provisional Normal example. An unranked player remains unassessed. No Effect Cards are inferred.

The thresholds are design choices, not hypothesis tests or fitted breakpoints. The volume floors approximate progressively tighter binomial precision near 50% and ensure repeated appearances. Lower tiers tolerate modestly negative scoring for repeatable secondary actions. Percentiles favor distinctive choices. A common absolute floor makes rare families harder to earn. No putback reaches 100 attempts here. Test family-specific floors and calibration in another season before balancing damage or energy. Identical evidence always gets the same rule, regardless of name.
