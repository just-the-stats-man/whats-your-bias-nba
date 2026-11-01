# DunkAPI free comparison: prepared, not executed

Prepared **2026-10-31**, against verified Phase 4 revision `05d63ef`.
No authenticated request, new subscription, trial or paid credit use is
authorized by this preparation. The user's conditional Tracking approval does
not authorize DunkAPI spending. A key alone never supplies request approval.

## Pinned local sample and budget

Run `Rscript scripts/prepare_provider_pilots.R` from the repository root.
It opens `data/processed/nba.duckdb` **read only**, verifies the entire database's
SHA-256 before/after, and preserves these private files under ignored
`data/processed/provider_pilot_2026-10-31_v2/`:

- `cohort.csv`: 20 unique canonical games, four per purposive stratum: missing
  local PBP within the provider's claimed era; existing 2003–04 PBP; existing
  2015–16 PBP; modern noncertified shooting; modern certified controls.
- `requests.csv`: explicit per-game request plan. Each game allows one
  `get_game` (5 credits), first `get_plays` page (10), and **at most one**
  conditional further PBP page (10): **500 maximum hypothetical credits**.
- `local_evidence.rds`: exact local games, team/player boxes, PBP, shot
  candidates, certified shots and reconstruction statuses for comparison,
  plus the registered input hash inventory. No restricted observations are
  copied into Git.
- `receipt.rds`: warehouse and method hashes, hashes of all three artifacts,
  registered input count, zero provider calls and read-only access assertion.

The date/ID-sorted selection includes regular season, postseason and observed
OT when available within each stratum, then spreads remaining games over dates,
including the latest remaining date when there is one open slot.
Missing PBP means OT is **unknown**, not absent. This is a diagnostic sample,
not a probability sample of league games. No measured provider coverage or
independence is implied by selecting a game.

Unchanged resumes verify and reuse the saved artifacts. A changed warehouse,
method or artifact fails closed and requires a separate versioned snapshot.
No network calls, provider key lookup, raw-data overwrite, source registration,
canonical publication or historical reconstruction occurs during preparation.
The preliminary `provider_pilot_2026-10-31/` sample is retained privately; v2
improves the modern season spread without overwriting those earlier artifacts.
Optional script arguments are `DATABASE_PATH OUTPUT_DIRECTORY` for a separately
versioned future snapshot. The source-hash key includes the endpoint cost rules.

## Conditions before the free live pilot

The [current price page](https://dunkapi.com/pricing) advertises 500 free credits
and no card requirement. Its wallet fallback is automatic when plan credits
run out. The [terms](https://dunkapi.com/terms) specify a top-up to a total of
500 for qualifying accounts, not a monthly accumulating allowance. These are
provider claims, not this account's verified balance.

The user must configure a free account/key locally and confirm **at least 500
available genuinely free credits**, zero paid wallet balance, no paid/past-due
subscription and no auto-recharge/overage mechanism. Do not add a payment card
or wallet. Keep accepted terms/version and this account check privately. A
smaller confirmed allowance requires a newly bounded smaller plan. Stop when
credits are exhausted; do not buy or assume an error is refunded.

After the scope/balance check and explicit free-request approval, use the
existing [private approval-file procedure](paid_source_activation.md) with
only `get_plays` and `get_game`, a maximum of 500 credits and a short expiry.
No approval file is generated or enabled by this preparation. The same private
approval ID, request cache and ledger must be used across the complete pilot
so its cap cannot reset per game. Existing transport reserves failed calls,
spaces requests by at least 6.1 seconds, and never automatically retries.

The [PBP schema](https://dunkapi.com/docs/get-plays) defaults to 200 rows; request
the documented targeted limit only after confirming the server response. Read
the **actual** `next_offset`. Do not guess page offsets from 1000 or assume one
page covers a game. Page two is optional; after two pages mark any remaining
continuation **truncated/unresolved**, with no third call or new budget.
The manifest is a plan, not an executable batch. In particular, do not run the
existing production-ingestion CLI against the verified warehouse during the
pilot: use `dunkapi_fetch()` for immutable receipts and normalize into a separate
staging database after reviewing the first live response.

## Comparison and decision rules

1. Preserve each complete raw response, SHA-256, endpoint, parameters,
   pagination/truncation status, provider freshness and terms receipt privately.
   Inspect the first live schema before accepting the rest; offline mocks do
   not establish live validity. Keep duplicate rows and contradictory versions.
2. Confirm each returned game against the pinned season/date/home-away teams;
   numeric IDs that resemble ESPN IDs are not sufficient proof. Check native
   player/team IDs with reviewed mappings. Native sequence is not automatically
   the canonical event ID. Require uniquely supported event links using actor,
   team, period/clock, outcome/type and available native provenance; ambiguous
   same-clock sequences remain unmatched.
3. Compare per-game/team observed FGA, FGM, 3PA, 3PM and FT classifications with
   the pinned canonical boxes and observed events. `shots_only` includes FTs;
   an increased shot-like count is not a recovery of field-goal attempts.
   Separate missing values from zeros, preserve missing coordinates, and leave
   coordinate normalization unverified until the native frame is established.
4. Report identical existing events, newly supported values, genuinely missing
   attempts, missing-PBP gains, conflicts, duplicates and ambiguous/unmatched
   observations separately by game, season and stratum. Deduplicate across pages
   for comparisons without deleting raw observations. Keep modeled expected
   points and win probabilities separate from observations.
5. Count newly certifiable games only after **all existing** game/team/player
   and shooting gates pass. Keep failures in staging. Do not change physical
   reconstruction or infer missing substitutions/defenders from this sample.
   Shared or uncertain upstream lineage counts as **not independent**.
6. Summarize actual credits reserved, completed games, free-only status and
   useful marginal observations. No benefit is reported before live evidence;
   zero additional useful observations is a valid outcome. A paid plan remains
   outside this authorization even if the free pilot is valuable.

Current blocker: no verified free-account balance, configured pilot credential
or activated private request approval. All feasible offline preparation is
independent of that blocker and preserves the Phase 4 warehouse.

## Local preparation verification

The final v2 snapshot contains 20 games / five strata and a 60-row request plan
with a 500-credit maximum; 20 of those requests are conditional second pages.
Observed sample seasons are 2003–04, 2004–05, 2014–15, 2015–16, 2021–22 and
2023–24. Four games have missing local PBP; among the other 16, four have
observed overtime and eight are postseason games. This is local evidence only,
not a claim that DunkAPI supplies those games.

The 4,863,307,776-byte production database had identical before/after SHA-256:
`afce6fc8fa338cae0cbd843c3e711cfa85ff4bccad6192b95503d7fffb26eb79`.
The snapshot retains all 10,981 registered input hash records. The prior
259-check Phase 4 production report is unchanged; this read-only preparation
does not rerun or replace that expensive production audit. Existing warehouse
counts, source provenance and certification methods are unchanged.

All 452 existing assertions were included in a passing full local test run.
The final offline pilot fixtures add 16 passing assertions, covering stable
sampling, recent-season inclusion, missing-OT preservation, observed postseason/
OT inclusion, invalid IDs, insufficient strata, game-first validation order,
the 500-credit ceiling and actual-offset pagination. The combined revision is
also exercised by the repository's offline GitHub CI workflow.
