# Public PBP Stats API assessment

Reviewed **2026-11-01** against the [OpenAPI specification](https://api.pbpstats.com/openapi.json),
[interactive docs](https://api.pbpstats.com/docs), and
[first-party notebooks](https://github.com/dblackrun/pbpstats-api-code-examples).
The downloaded specification describes OpenAPI 3.0.2 / API version 0.1.0:
**38 GET paths and 98 response/enum schemas**. The pinned specification SHA-256
is recorded in `config/pbpstats_public_api_interface.json` and every client receipt.

## Public API versus paid Tracking

`api.pbpstats.com` is the documented public PBP statistics service. No global
or operation-level authentication requirement or security scheme is declared
in the inspected specification. All four small anonymous probes worked without
credentials, Patreon cookies or a Tracking session.

`tracking.pbpstats.com` is the separate subscribed interface inspected in
[Phase 5](../phase5/runbook.md). The public specification's 1,985 named response
properties contain no closest-defender, dribble or touch fields. This does not
assert that an undocumented field can never exist; it means the subscribed
tracking measurements are **not established public-API capabilities**.
Public `shot_quality` is a PBP/location/context model, not paid Tracking's
filter-profile `p_exp`/`l_exp` or an optical proximity measurement.

The public API supplies a documented automated alternative for its own PBP
queries. It does **not** supply a verified alternative to the paid Tracking
exports, expand that membership's rights, or establish permission for historical
bulk collection, permanent storage or publication. No Tracking adapter,
permission receipt, browser content or production table was changed.

## Complete interface inventory

- [Endpoints](endpoints.csv): all 38 paths, method, family, response model and
  whether authentication is declared.
- [Parameters](parameters.csv): names, path/query placement, required flags,
  declared types, enums, formats and defaults.
- [Response properties](fields.csv): schema/property names, required flags,
  types and references across all 98 schemas. These are interface facts, not
  redistributed basketball observations.
- [Local season comparison](local_coverage_comparison.csv): existing frozen
  canonical coverage versus the provider's advertised starting season.

Several models are permissive: many statistics are optional and some success
responses, including on/off, have an untyped schema. An HTTP 200 is not proof
of populated fields, correct identities or complete data. The possession-finder
description additionally documents dynamically named player/opponent filters
that are not explicit OpenAPI parameter entries. Conditional requirements in
prose, such as on/off's Stat/PlayerId requirements, also need review. The
generated parameter catalogue is the machine-declared surface, not a claim
that every prose-defined filter is represented there.

## Historical value and priorities

The [provider's home page](https://www.pbpstats.com/) advertises NBA statistics
from **2000–01**. The specification does not establish a complete schedule,
per-endpoint historical extent, latest complete season, or missing-game policy.
The probe covers 2001–02, 2015–16 and 2023–24; it does not establish every season.
Our canonical boxes begin in 1993–94 and admitted canonical PBP in 2001–02;
older NBA-native boxes/events also already exist locally. The public service
could offer additional reconstructed views and a 2000–01 comparison opportunity,
not proof of novel observations or a solution to pre-2000 gaps.

| Priority | Endpoint family | Analytical value / important boundary |
|---|---|---|
| 1 | `/get-game-stats` | One native GameId; Type is Player, Lineup or LineupOpponent, **not Team**. Team results are embedded. Period/FullGame entity stats can flag score, count, membership or playing-time discrepancies. Lineup totals are not chronological five-player stints. |
| 1 | `/get-possessions/nba` | Team/date/period/start/score/event filters; returned start/end clocks, descriptions, FG/rebound/turnover counters and video links can guide event-order/rule investigations. Events is a description string, not a complete raw event array. The documented 500-row cap prevents assuming complete results. |
| 2 | `/get-playing-time-distribution/nba` and WOWY distributions | Player/on-off exposure and game-level time summaries can inform minute/participation checks. Clock frames and completeness must be verified before reconstructing substitutions or intervals. |
| 2 | `/get-lineup-opponent-summary/nba`, lineup-player/subunit stats | Five-player versus five-player aggregates, minutes and efficiencies can identify unexpected quintets. This is distinct from Tracking's player-matchup matrix and does not assign individual defensive responsibility. |
| 2 | `/get-shots/nba` / shot-query summaries | PBP shot outcomes, optional IDs/coordinates/context and estimated shot quality. The published shot-query parameters do **not** include GameId or dates; do not invent an undocumented game filter or fetch a season merely to obtain one game. |
| 3 | Games, team/player lists, totals, game logs | Candidate schedules, entity dictionaries and comparison totals. Provider coverage/definitions and upstream dependencies must be checked; no new IDs are admitted from a name match. |
| 3 | On/off, WOWY, starter-count, assist-combo, pace/efficiency | Useful derived exposures and context once rights and schemas are established. They are reconstructed/derived statistics, not newly observed tracking events or causal impact estimates. |
| Defer | Live, leverage, win probability, endgame models | Modeled/live outputs are lower priority than historical reconstruction correctness. No polling or model development was started. |

The first two endpoints are implemented in the deliberately narrow client.
Other documented routes require additional schema/scope work before enabling;
they are not silently treated as supported by the client.

## Identifier and definition constraints

The specification and [parser documentation](https://pbpstats.readthedocs.io/en/latest/quickstart.html)
use NBA-native game/player/team IDs. Keep ten-digit game strings and leading
zeroes; join through reviewed NBA/canonical bridges. Player/team IDs are not
our `espn:` identifiers. Names remain labels.

Lineup IDs encode five player IDs separated by hyphens, sorted **lexically as
strings**. They identify a combination, not one contiguous stint. Joint lineup
opponent entities need their own interpretation. Never infer player positions
or defensive assignments from ID order.

The shot model includes required `gid`, lineup/opponent-lineup fields and outcome,
but shooter ID, period, `event_num`, `poss_num`, coordinates and many contexts
are optional. The possession-finder schema has no universal standalone possession
ID. An optional shot `poss_num` is not our possession key; game/period/parser
version and unique evidence would be required before linking. Missing IDs or
measurements remain missing. Source x/y are not normalized without verifying
their coordinate frame. FullGame lineup rows cannot establish exact rotations.

Possession definitions differ. The home page describes short-ending/heave
exclusions, and the [library implementation](https://github.com/dblackrun/pbpstats/blob/main/pbpstats/resources/enhanced_pbp/enhanced_pbp_item.py)
contains special final-two-second counting rules. The hosted parser/version and
overrides are not attested by the API version string. Reconcile definitions
before labeling a difference a reconstruction defect; preserve both results.
Team rebounds, team versus player turnovers, non-possession FT points and
shot-zone definitions also need compatible denominators. A ratio/model is not
an observed zero or an independent box-score reference.

## Small live diagnostic

First-party notebooks explicitly demonstrate anonymous scripted GET requests.
Together with the user's request, this supports the **small ordinary public
read** performed here; it is not a formal data-license or bulk-access grant.

The bounded plan made four requests, spaced at least five seconds apart:
three single-game Lineup queries (two locally unresolved historical cases and
one modern certified control), plus one team/date-scoped possession query for
the control. All passed the implemented interface subset guards. The three
game identities and final scores agreed with reviewed local records. The
possession count differed from the local control and requires definition/filter
and sequence review; it was not used to change either reconstruction.

No API response body was persisted, no raw record/fixture is in Git, and no
source-derived research article or model was published. Private request receipts,
hashes, technical diagnostics and the local comparison flag are under ignored
`data/processed/pbpstats_api_audit/`. The responses were processed in memory.
The completed probe resumes from metadata without repeating calls. **Zero
canonical games, shots, possessions, lineups or certified games were added.**

## Shared upstream and independence

The home page attributes its statistics to the `pbpstats` parser. Its
[documentation](https://pbpstats.readthedocs.io/en/latest/quickstart.html) describes
NBA Stats, data.nba.com/live feeds, event-order fixes and period-starter overrides.
Those observations overlap our historical NBA datasets. SportsDataverse/ESPN
and other providers may also ultimately reflect the same NBA events; a different
host/parser does not establish independent ground truth.

API agreement is therefore an **implementation cross-check**, and disagreement
is an investigation lead. Every client receipt sets `independent=FALSE`.
No existing independent-total gate or certified record was weakened or replaced.

## Limits and permissions

No requests-per-second quota, bulk entitlement, hosted-response retention grant,
publication grant or API data license was found in the inspected docs/examples.
The specification has no declared terms-of-service/license field. The Python
parser's [MIT software license](https://github.com/dblackrun/pbpstats/blob/main/LICENSE)
does not license hosted sports data; the examples repository does not expose a
license grant establishing those data rights. See [provider questions](permissions.md).

The possession finder explicitly caps results at 500. No page, offset, cursor or
limit query parameter is declared anywhere in this snapshot. Other endpoints
do not thereby become unlimited or complete. Whether possession summaries cover
the whole filtered scope or only the returned subset is unestablished at the cap.
The client never paginates, slices date grids or follows an undocumented cursor.

The client's five-second pacing, four-request probe and response-size guard are
**our conservative controls**, not the provider's advertised allowance. It honors
Retry-After and stops without retrying. Broader collection, retained caching,
modeling/publication rights and redistribution still require clarification.
Paid Tracking permissions remain separately unverified and unchanged.

See [client usage and verification](client.md) for optional activation and
reproducibility. No additional subscription, authentication or billing mechanism
was enabled.
