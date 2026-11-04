# Phase 5: authenticated inspection and guarded staging

Current checkpoint **2026-11-04**: [the pilot report](pilot.md) records scoped
private retention/research permission, one internally validated league Defense
aggregate staged privately, and the exact browser-control blocker preventing a
new player-level export. Automated/bulk permission remains unknown; production
is unchanged. See [current permission status](permissions.md).

The inspection and original verification below describe **2026-11-01** and are
retained as history. Their earlier permission status and staging counts are
superseded by the linked checkpoint. No additional permission clarification is
required for the bounded ordinary-export pilot now authorized by the user.

## Archived inspection and original staging verification (2026-11-01)

Status **2026-11-01**: the user reports an active one-month $10 membership.
The existing in-app browser now recognizes Tracking Access. All three official
CSV export pages were accessible **without restarting authentication**. Earlier
Chrome URL-identification failures were computer-control failures, not proof
that the user was signed out. Keep the authenticated tab for resumption.

**Retention, modeling/publication and automated/bulk-export rights remain
unverified. No real Tracking rows have entered staging or production.**
One one-row official CSV was downloaded for temporary schema inspection through
the ordinary website. Its source values are not in Git. No bulk acquisition,
API scraping, purchase, upgrade or subscription change was performed.

## What the authenticated interface establishes

| Family | Seasons offered by its selector | Types / units offered |
|---|---|---|
| [Tracking shooting exports](https://tracking.pbpstats.com/stats-nba-tracking-shot-export) | 2013–14 through 2026–27 | Regular Season / Playoffs / Play In; Team Totals, Player Totals, Opponent Totals, Game Logs, Period Logs |
| [General tracking exports](https://tracking.pbpstats.com/stats-nba-tracking-export) | 2013–14 through 2026–27 | Same season types; Team, Player, Opponent totals and Game Logs |
| [Matchup exports](https://tracking.pbpstats.com/stats-nba-matchup-export) | 2017–18 through 2026–27 | Regular Season / Playoffs / Play In; exact CSV schema uninspected |
| [Individual shooting browser](https://tracking.pbpstats.com/stats-nba-tracking-shots) | 2013–14 through 2026–27 | Regular Season / Playoffs; player/team/opponent, date bounds, event and on/off filters; Get CSV and table CSV controls |
| [Hand-tracked NBA shots](https://tracking.pbpstats.com/shots/nba) / [rebounds](https://tracking.pbpstats.com/rebounds/nba) | 2019–20 through 2026–27 | Regular Season / Playoffs; selected annotations, not full-season coverage |
| [Shot difficulty](https://tracking.pbpstats.com/stats-nba-tracking-shot-difficulty) | 2013–14 through 2026–27 | Team / Opponent / Player; Totals / Game Logs; modeled expected FG% |

These are **selector ranges**, not certified season-by-season completeness.
A menu offering Play In does not establish that such data exists in every
listed season. The latest season is ongoing. A 2013–14 league Possessions
summary and a 2023–24 league Defense/Possessions summary returned a record;
that does not establish game/player completeness or a complete league denominator.

The shooting-export page warns that NBA tracking classification changes in
**2018–19** affect blocked shots and shot-clock-off classification. It says
blocked attempts appear excluded before the transition and included afterward;
clock-off shots move from period-time classification to the final shot-clock
bucket. Preserve the provider's stated uncertainty. Do not manufacture blocked
attempts, reinterpret clock-off shots, or force unlike FGA definitions to match.

The shooting browser explicitly offers proximity buckets 0–2, 2–4, 4–6 and
6+ feet; dribble labels 0, 1, 2, 3–6 and 7+; touch duration <2, 2–6 and 6+
seconds; and six shot-clock ranges. These stay categories, not midpoint distances
or precise durations. Its visible table includes player/date/team/opponent,
period/time, shot and possession-start types, tracking buckets, assists and blocks.
Native game/event/player IDs in its actual CSV remain unverified.

General tracking offers Defense, Drives, Elbow Touches, Paint Touches, Passing,
Possessions, Rebounding, Speed and Distance, and Post Touches. The Possessions
summary contains touches, frontcourt touches, time of possession, seconds and
dribbles per touch, and possession-normalized totals. It is **aggregate context**,
not an individual-possession tracking feed. Do not join those rows to every
warehouse possession or silently substitute its denominator for ours.

Matchup time/frequency totals rendered a **player-name matrix** for a selected
team/opponent. Minutes versus percentages and offense versus defense are separate
settings. Visible names are insufficient for ID mapping. Matchup time is not
evidence assigning responsibility for each possession.

The difficulty page defines `p_exp` using the shooter's preceding two-season
average for the filter profile and `l_exp` using the league average. These are
provider estimates, not observed shot outcomes or independently fitted models.

## Small export and unresolved shot probe

The ordinary table CSV control exported one **2023–24 regular-season league
Defense aggregate**, 171 bytes and eight columns:

`Steals`, `Blocks`, `DReb`, `Def Rim FGM`, `Def Rim FGA`, `Def Rim FG%`,
`Possessions`, `Def Rim FGA Per Poss`.

This file has **no game, player or team identifiers**. Its scope comes from the
observed interface selections, not invented row identifiers. It cannot add an
individual shot, possession or player matchup. Do not extrapolate its schema
to the separate season-wide export endpoints, whose ID columns remain unknown.
It also omits a final newline. The inspector now handles that in memory, with
a regression test proving the original bytes/hash are unchanged.

Inspection metadata (headers, row count, parser adjustments, SHA-256) is private:
`data/processed/pbpstats_tracking/inspection-<sha>.json`. The downloaded file
remains in the browser's Downloads location for temporary inspection; it was
not copied into the permanent authorized-data cache. The download does not
establish permission for permanent retention. Obtain the provider's retention
conditions before keeping or integrating the source beyond inspection.

A bounded LAL/LeBron James query around 2023-10-24 returned no shot rows with
both blank and explicitly selected tracking categories. Same-date and bracketed
date bounds were tried. This is an **unresolved filter/linkage/source-coverage
question**, not zero FGA or proof that the game is absent. No additional query
grid, bulk export or balancing observation was generated. Ask the provider to
confirm date/filter semantics and coverage of that scope before expanding.

Current real-data result: **one aggregate inspected; zero verified game/player/
shot matches; zero real rows staged; zero new certified attempts or physical
reconstructions**. Identifiers are not applicable to the inspected aggregate;
this is not a failed player/game join. No coverage percentage can yet be claimed.

## Importer and minimal user work

The user has completed sign-in. The remaining external requirement is written
[permission clarification](permissions.md). The assistant handles schema
inspection, contract preparation, ID review, importing, validation and reports;
the user need not clean CSVs or copy values into tables.

Once the relevant rights are confirmed, use the normal authorized export
control. If automation remains prohibited, the only recurring manual step is
selecting/saving the approved CSV; provide its local path. No password, cookie,
OAuth token or API key belongs in chat or the repository. No undocumented
Tracking API was established by this inspection. The public PBP Stats API is a
separate interface, not proof of an entitlement to protected Tracking endpoints.

```powershell
# Safe schema inspection only: no database writes or provider calls.
Rscript scripts/pbpstats_tracking.R inspect 'C:/path/to/official-export.csv'

# Run only after the assistant reviews the real schema and written rights.
# Contract and permission files remain private; examples are disabled.
Rscript scripts/pbpstats_tracking.R import 'C:/path/to/official-export.csv' `
  'C:/private/reviewed-contract.json' 'C:/private/permission-receipt.json'
```

The default database is `data/processed/pbpstats_tracking/staging.duckdb`.
The CLI opens the canonical warehouse **read only** for references. Both the
CLI and adapter reject a canonical database as an import destination. Real
ingestion requires confirmed manual-export/local-storage permission plus hashed
written evidence. If post-cancellation retention is unknown or prohibited,
an explicitly confirmed bounded term within membership is required; expired
permissions block import and analytical views. Expiration does not delete files
automatically: resolve lawful removal/retention before the deadline.

Source bytes, contract, selected filters, export timestamp when known, permission
evidence, reference snapshot, hashes, method version and Parquet derivatives
remain private and immutable. An unknown export date stays missing. Source
records and rejected values remain preserved. Receipt changes require a new
reviewed ID; conflicting versions exclude analytical use. Identical repeats
do not inflate observations. References must be one-to-one; names are not IDs.
Shot links require a corroborated native event key or a unique exact combination
of game/player/team/period/clock/value/outcome. Ambiguity remains unresolved.
No nearest-defender assignment is written to canonical matchup tables.

Singleton league summaries use captured source scope and have null game/player/
event IDs. Aggregates are never expanded into individual events. Separate
statuses distinguish missing values, failed validation, observed categories,
reconstructed values and provider estimates. Modeling rights control internal
research access independently of derived-publication rights. No public raw-data
view or automatic production publication is supplied.

Private reports are generated by season, player, unit, metric and validation/
link status, with conflicts and usable-value counts. Overlapping filters are
not independent attempts; comparison requires compatible definitions and
denominators. See [research value and selection limits](research_value.md).

## Verification and resumption

Phase 4 remains **36,426 games; 3,641,807 canonical / 3,040,069 certified shots;
9,669 fully reconciled games**. All 10,981 registered input records are unchanged.
The byte-identical production hash is
`afce6fc8fa338cae0cbd843c3e711cfa85ff4bccad6192b95503d7fffb26eb79`.

The 468 baseline assertions passed before changes. The final local suite passes
**564 assertions**, including 96 new Tracking assertions. Eight fresh
[preservation checks](preservation_checks.csv) pass. They preserve the previous
259-check production report and original method fingerprints; they **do not
claim the expensive production audit was rerun**. A read-only reference probe
checked one reviewed NBA/canonical game bridge, 30 roster rows and 171 existing
certified shots; these are reference records, not new Tracking observations.

```powershell
Rscript scripts/test.R
Rscript scripts/verify_phase5_preservation.R
Rscript scripts/phase5_reference_probe.R
```

`data/processed/phase5/` holds the sealed baseline receipt and private logs.
Do not replace it or rerun historical acquisition/reconstruction. The disabled
JSON examples are templates, not permissions or verified production schemas.
Clean-checkout tests and the offline GitHub CI workflow verify code with
synthetic fixtures; no paid data or authentication is required for CI.
