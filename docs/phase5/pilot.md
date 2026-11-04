# Tracking pilot checkpoint — 2026-11-04

**Partially completed.** One previously downloaded ordinary CSV is now retained,
staged and internally validated under the scoped permission recorded privately.
The requested new player-level shooting/defender-distance sample remains
blocked by browser control. No production data changed. Data attribution:
**[PBP Stats Tracking](https://tracking.pbpstats.com/)**. This report publishes
sample/validation metadata, not restricted raw statistical values.

## Acquisition and actual grain

The existing in-app browser still lists tab 3 at the official shooting-export
page. Binding that existing tab returned exactly **`browser.user is unavailable.`**
on 2026-11-04. This is not evidence of being signed out. No new browser session,
authentication restart, cookie extraction, hidden endpoint, automated download
or bulk request was attempted.

The usable input is the **2026-11-01 ordinary table CSV** from the authenticated
[general Tracking totals page](https://tracking.pbpstats.com/stats-nba-tracking-totals),
with League / 2023–24 / Regular Season / Defense selected. It is 171 bytes,
one league-season row and eight columns. The source SHA-256 remains
`d6708ddaf36fbe27e64f2a69c9b6efd4a93ff323301d86c35084bed00bc3abf1`.
The exact export timestamp is unknown and remains null. This is a pre-existing
sample, not a newly obtained representative player sample.

| Actual columns | Preserved interpretation |
|---|---|
| Steals, Blocks, DReb | League aggregate counts; DReb is defensive rebounds |
| Def Rim FGM, Def Rim FGA | Provider-defined defensive-rim aggregate counts; exposure/rim definition unverified |
| Def Rim FG% | Displayed fraction, not percentage points; arithmetic matches FGM/FGA at four decimal places |
| Possessions | Provider aggregate denominator; not individual possessions or a verified equivalent to our reconstruction |
| Def Rim FGA Per Poss | Provider-computed ratio, matching its exported counts at four decimal places |

Six fields are retained as observed provider counts; the two deterministic
displayed ratios are labeled reconstructed. No shot, possession or lineup is
created from this aggregate. No defender identity or precise defender distance
is present. Closest-defender buckets, dribble/touch categories and player/game
identifiers remain **not collected in this sample**, not recorded zero values.

## Sample, matching and validation

| Season / scope | Source rows | Populated fields | Internal checks passed | Game/player/shot links |
|---|---:|---:|---:|---|
| 2023–24 regular season, league Defense | 1 | 8/8 | 9/9 | Not applicable; no native identifiers |

All eight cells are populated and pass type/range checks. The nine additional
checks validate six nonnegative integer counts, makes not exceeding attempts,
and both ratios using the source's displayed decimal precision. Undefined
0/0 ratios are not certified as zeros. Missing values and arithmetic failures
remain explicit. These are **internal consistency checks, not independent
verification of the provider's observations or completeness**.

The read-only warehouse comparison finds 1,230 regular-season games, 2,460 team
boxes and 30 teams for the selected season. Those are warehouse scope counts,
not evidence that the provider included every game or team. Zero of the eight
source metrics currently has a compatible warehouse comparison:

- Canonical boxes do not retain steals, blocks or defensive rebounds; total
  rebounds cannot substitute for defensive rebounds.
- Defensive-rim exposure and included observations are unverified; no geometric
  definition is guessed from warehouse coordinates.
- Provider possession definitions and included game IDs are unverified. The
  warehouse's certified possession subset is also incomplete. Its denominator
  is not substituted for the provider denominator.

Thus **matching success is not applicable**, not 0% of attempted player joins.
Recoverable expected-attempt share, provider game inclusion, and season/player
completeness remain unknown. No new event or player measurement is certified.

## Historical availability and analytical value

Previously inspected selectors offer shooting/general Tracking seasons from
2013–14 through 2026–27, matchups from 2017–18 and hand annotations from 2019–20.
Only the 2023–24 Defense singleton has been staged; selector ranges are not
verified data coverage. The 2018–19 blocked-shot/clock-off definition seam and
the earlier empty single-player shot query remain unresolved. See the
[inspection runbook](runbook.md) for the observed interfaces and caveats.

The singleton can provide attributed league context and a denominator/format
diagnostic. It supplies **one aggregate observation, not eight independent
samples**, and cannot fit player models, estimate individual defensive pressure,
or support trends from a single season. With compatible additional scoped
aggregates, league descriptive trends could become useful after inclusion and
definition checks. Player shooting, defender-distance comparisons, shot-level
lineup adjustment and causal claims are not supported by this pilot.

## Private artifacts and reproducibility

The immutable CSV and hashed permission evidence are under
`data/raw/authorized/pbpstats_tracking/`. The separate staging database,
reviewed contract, original private permission report/receipt, reference RDS,
Parquet files, validation reports and audit receipt are under
`data/processed/pbpstats_tracking/`. Both roots are ignored by Git.

The existing importer preserved all source fields and null identifiers. An
identical second import returned `reused: TRUE` after checking artifact hashes;
there is one snapshot, one observation and eight metric values, without replay
inflation. The new audit is read only and checks the archived bytes, evidence,
method, metric statuses and native grain before reporting arithmetic results:

```powershell
Rscript scripts/audit_pbpstats_tracking_defense.R
Rscript scripts/test.R
Rscript scripts/verify_phase5_preservation.R
```

The audit emits private `arithmetic_checks.csv`, `warehouse_comparison.csv`,
`pilot_summary.csv` and a hashed-method `audit_receipt.rds`. Public code tests use
the real header names with **entirely synthetic values and permission evidence**.

## Next bounded acquisition

Resume the existing authenticated tab when browser control is available. Prefer
a small identifiable player/game shooting result with defender-distance
categories; inspect its actual CSV before defining a contract. If the ordinary
interface yields aggregates, preserve its player/game/filter grain and reconcile
only disjoint, definition-compatible counts. Require verified native IDs or a
documented unique mapping; names alone do not certify identity. No full-season
export or Tracking transport automation is authorized by this checkpoint.

If browser control remains unavailable, a normal user-saved player/game CSV and
its selected filters/local path would remove the acquisition dependency. No
new credentials, purchase or broader rights are needed for that limited step.

The separate public API remains optional for targeted reconstruction diagnostics.
The existing **94-versus-95** possession discrepancy is unresolved; no new API
collection or permission inference was made during this work.

## Verification at this checkpoint

All **657 assertions** pass locally, including the prior 612 and 45 new
synthetic aggregate/permission/resume assertions. All **eight fresh production
preservation checks** pass. The database bytes and 10,981 registered input
records are unchanged; the existing 259-check production report remains
preserved. The expensive historical reconstruction/audit was not rerun.

Clean-checkout fixture verification and GitHub's offline workflow require no
membership, private exports or permission receipt. CI results are attached to
the published commit; this partial pilot does not certify new player cohorts or
complete the warehouse.
