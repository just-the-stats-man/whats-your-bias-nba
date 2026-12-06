# Product data quality and coverage

This is the current product-facing summary. Keep the phase reports as dated evidence. Use the publication manifest and its coverage tables to update this summary when a new input snapshot is validated.

Two inputs passed the same Sprint 1 extraction checks. The frozen execution Parquet export uses the October 25 game-export timestamp, 2026-10-25T21:19:10Z. The production DuckDB was also extracted through a read-only connection using its October 26 snapshot timestamp, 2026-10-26T06:49:50Z. The latest admitted game in both inputs is October 22, 2026.

| Scope | Admitted games | Observed schedule inventory |
|---|---:|---:|
| All competitions, 1993–94 to partial 2026–27 | 36,426 | 41,755 |
| 2024–25 regular season, all 30 teams | 1,230 | 1,230 |
| 2024–25 regular season, Lakers | 82 | 82 |
| 2024–25 regular season, Denver | 82 | 82 |
| 2025–26 regular season, league | 1,213 | 1,230 |
| 2026–27 regular season in this frozen export | 16 | 16 |

The builder read 906,516 canonical player-game rows, including DNP and unresolved participation, and 72,852 team-game rows. Archive inventory is an observed denominator. The 2026–27 rows are a dated early-season snapshot with current-season presentation disabled.

For the 2024–25 regular season, Luka Dončić has 28 Lakers and 22 Dallas appearances. Anthony Davis has 42 Lakers and nine Dallas appearances. The controls also cover LeBron James, Austin Reaves and Nikola Jokić. The two team controls passed 18 comparisons using registered benchmark rows across points, shooting, assists and player turnovers. The benchmark comparisons retain the existing source lineage classification.

The league reference population has 580 observed player-season rows, with 349 qualifying under the proposed workload flag. The shooting flags include 345 for FG%, eFG% and approximate TS%, 307 for 3P%, and 277 for FT%. Player summaries include known metric game counts and participation statuses. Team and league summaries report inventory and admitted exposure.

The [saved Phase 4 reports](../phase4/runbook.md) document 3,040,069 certified shots, 2,181,653 reconstructed possessions, 642,771 lineup stints and 9,669 fully reconciled games. For example, 2023–24 has 165,682 certified attempts against 233,601 canonical box FGAs, and the Lakers have 86 of 87 observed games certified in 2024–25 across competitions. See the [shot report](../phase4/current/shot_completeness.csv), [component report](../phase4/current/reconstruction_completeness.csv), and [selection diagnostics](../phase4/selection_bias.md). Ordinary box profiles use their own validated box coverage.

The historical NBA-native layer extends to 1946–47 with metric-specific era and validation statuses. Its observed rows overlap canonical games. BoxScore Lab provider statistics keep their source-native definitions and multi-team season limitations. The paid Tracking pilot contains a single league-season aggregate in private staging. Player-level defender distance and assignments remain unavailable for product use.

## Runtime and refresh recovery

Windows Code Integrity logged events 3077 and 3033 for the local unsigned DuckDB 1.5.6 DLL. The file has Authenticode status `NotSigned`. The same pinned R library loaded on retry without policy changes, and all 684 local assertions passed. Treat the earlier enforcement event as a possible recurrence. A policy owner can approve a trusted supported distribution or an appropriately scoped supplemental rule, or designate an approved runtime. The frozen Parquet path uses the installed Arrow reader. See [Microsoft's event guidance](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/app-control-for-business/operations/event-id-explanations) and [supplemental policy guidance](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/app-control-for-business/design/appcontrol-wizard-create-supplemental-policy).

The [December 1 refresh](https://github.com/just-the-stats-man/whats-your-bias-nba/actions/runs/46574138249) fell back to building DuckDB 1.5.6 from source on Windows and failed on missing vendored headers before ingestion. Sprint 1 uses the dated October 23 Posit repository and Windows package binaries in Actions, changes the cache key, and smoke-tests a DuckDB connection immediately after restore. The dated index has 77 of the 79 locked versions. The remaining exact Matrix and lattice versions ship with R 4.6.0. The DuckDB ZIP was inspected and contains the 1.5.6 Windows x64 binary for R 4.6.0. The lockfile retains all existing versions.

The repaired [branch refresh](https://github.com/just-the-stats-man/whats-your-bias-nba/actions/runs/47612492408) completed on December 5, 2026 Pacific time with the existing SportsDataverse and benchmark adapters. Its latest admitted and benchmark dates are December 4. The two archives match on all 327 eligible date/home/away keys. The artifact admits 326 games covering all 30 teams and yields a separate dated publication candidate from the read-only builder. The audited inventory records competition even before admission.

Game `401910017`, the November 18 Lakers home game against `espn:26`, remains quarantined because of a broken event-to-player join. Eight admitted games each have one cross-source disagreement, comprising four turnover comparisons, two three-point attempt comparisons, one field-goal attempt comparison and one assists comparison. The other 318 matched games agree on the tested benchmark fields. The source inventory and benchmark agreement support the December 4 cutoff for this artifact. Review the affected scope and communicate missing Lakers exposure before enabling a public current-season edition. The candidate manifest keeps current-season presentation disabled.

The [branch offline CI](https://github.com/just-the-stats-man/whats-your-bias-nba/actions/runs/47612472552) passed dependency restoration, the repository test suite, fixture targets and analytical demo. Both workflow runs used the isolated sprint branch. Scheduled runs pick up its repair when it is merged into the default branch.
