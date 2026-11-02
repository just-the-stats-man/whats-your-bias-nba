# Optional public API client

The client in `R/sources/pbpstats_public_api.R` implements **GET-only** public
`game_stats` and single-date/team `possessions` queries. It never uses the paid
Tracking host, Patreon credentials, browser cookies, API keys, production DB
writers or canonical ingestion. Existing Tracking code/configuration is unchanged.

Default construction is disabled. The committed plan example is disabled,
expired and empty. Configuring a plan does not grant provider data rights.

```r
source('scripts/load.R')
plan <- jsonlite::read_json(Sys.getenv('PBPSTATS_PUBLIC_READ_PLAN'))
client <- pbpstats_public_api_client(plan)
response <- pbpstats_public_api_get(client, 'game_stats',
  list(GameId = '0022300001', Type = 'Lineup'))
# This exact request must be in the private plan; inspect validation/completeness.
```

The plan must contain an exact endpoint/parameter allowlist, native game IDs,
expiry, request cap and response-size bound. The public-read access basis refers
to the documented ordinary GET use discussed in [the assessment](assessment.md),
not a bulk or publication license. Only reviewed individual requests are enabled.
The possession wrapper requires one explicit date and checks returned game IDs
against the plan. Its typed interface rejects unknown parameters, including
keys, paid Tracking filters and undocumented possession filters.

Controls include:

- Minimum five seconds between request starts, one shared control-directory
  lock, and a persistent per-plan attempt ledger. Attempts are reserved before
  transport, including errors. Changing a plan under its old ID fails closed.
- At most ten attempts per configured small plan; the actual probe allows four.
  This is not an allowance to repeatedly create plans or split a bulk job.
- HTTPS fixed origin, no redirects or automatic retries, a 20-second timeout,
  a curl size guard when available and a post-download byte check. Narrow query
  scope remains essential, particularly for chunked responses.
- Retry-After numeric/HTTP-date cooldowns. Long cooldowns fail without a long
  blocking sleep. HTTP failures do not log the response body.
- Pinned interface types/enums, native ID format, five-unique-player lexical
  lineup format, period/count and shooting-identity checks. This validates a
  **semantic subset**, not the complete OpenAPI schema or real player identity.
  Roster/reference matching and analytical validation remain separate gates.
- Explicit distinction between an empty query, a 500-row cap boundary, a
  below-cap result and a complete game. Below-cap results are not certified
  complete. Game lineup aggregates are not event-ordered stints.

## Caching and rights

Default caching is an in-memory raw-byte cache with a one-hour freshness window.
Exact request/type/spec fingerprints are verified on reuse. Metadata-only
request controls are saved in ignored `data/processed/pbpstats_public_api/control/`.
No raw response is written in this mode. The local probe did not retain API bodies.

Persistent raw caching is optional and **blocked without separate written,
hashed, unexpired local-retention evidence**. The private plan's `cache_permission`
must supply `local_retention`, `evidence_path`, `evidence_sha256` and an ISO UTC
`expires_at`. The provider's actual scope/conditions must be reviewed first;
these fields are not self-issued permissions. Expiry blocks cache reads too.
No indefinite retention or post-cancellation right is assumed.

Authorized persistent caches preserve byte hashes and immutable receipts under
ignored `data/raw/authorized/pbpstats_public_api/`. A control index checks receipt
and response hashes; corrupted content is rejected, not silently overwritten.
Receipts record query/spec/interface fingerprints, freshness headers, time,
access basis, retention evidence and `independent=FALSE`. Publication permission
remains unverified even when local caching is permitted. This client publishes
neither raw data nor source-specific research views and never auto-promotes data.

## Reproduce without unnecessary requests

```powershell
# Public interface document only; no basketball observations are requested.
# First save the official OpenAPI JSON to the ignored path documented in script.
Rscript scripts/audit_pbpstats_public_api.R

# Local warehouse references and an exact small request plan; no API data call.
Rscript scripts/probe_pbpstats_public_api.R

# The live diagnostic is explicit and resumes completed entries without requests.
# Do not reset its ID/control ledger to repeat or expand a completed probe.
Rscript scripts/probe_pbpstats_public_api.R --live-documented-probe

Rscript scripts/test.R
Rscript scripts/verify_phase5_preservation.R
```

The specification snapshot is documentation, saved under ignored
`data/processed/pbpstats_api_audit/openapi.json`. The independently compiled
interface and factual catalogue are committed; no notebook implementation or
response data is copied into fixtures. Regenerating the interface is a reviewed
code change. Its fingerprint invalidates mismatched requests/cache entries.

Offline tests use synthetic mocked transports only. They cover scopes, IDs,
enums, missing fields, fractional/invalid counts, lineup ordering, cap semantics,
request budgets, pacing, cooldowns, redirects, transport errors, byte limits,
cache reuse/corruption and separate retention evidence. No paid dataset, account
or live service is required by CI. Clean-checkout reproduction uses the fixture
pipeline, not a copy of the private production warehouse.

Detailed live diagnostics stay private because broader publication/retention
rights are unresolved. No full historical rerun, new data registration or
production publication was performed. The original 259-check production audit
is preserved; fresh bounded preservation checks do not pretend to re-run it.
