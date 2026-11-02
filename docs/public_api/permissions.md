# Public API permissions and provider questions

As of **2026-11-01**, official API documentation and first-party request examples
support small anonymous programmatic GET reads. Four narrowly scoped requests
were used for the user's technical diagnostic. This is distinct from asserting
a data license or a bulk-use/storage/publication entitlement.

| Feature / use | Current status |
|---|---|
| Anonymous ordinary public GET | Documented and successfully probed |
| Native game/lineup format and game identity checks | Probed; actual canonical mapping still requires reviewed bridges |
| PBP possession, lineup, shot and on/off capabilities | Documented; only two narrow endpoint families enabled in our client |
| Memory-only inspection and offline mocks | Implemented; no API bodies retained from the live probe |
| Persistent raw caching | Implemented but requires written retention evidence; not enabled here |
| Bulk extraction, quotas/rate limits | Not established; no bulk job authorized or performed |
| Statistical modeling / derived public results | Not established for hosted responses; no such research published |
| Raw redistribution | Not established; no raw API fixture/data in Git |
| Paid Tracking variables / exports | Separate service and unverified downstream rights; no entitlement inferred |

Prepared inquiry, **not sent**:

> For api.pbpstats.com, what request rate, concurrency, daily volume and bulk
> historical limits apply? Are local caching, long-term retention, statistical
> modeling and publication of derived articles/figures/model outputs permitted?
> Please specify attribution, commercial-use, deletion and raw redistribution
> restrictions, including upstream NBA conditions. These questions are separate
> from the Tracking subscription's rights.
>
> Which NBA seasons/endpoints are complete, and which parser version/overrides
> back the hosted service? For the 500-possession finder, do aggregate results
> cover all matching possessions or only the returned subset? Is a supported
> pagination mechanism available? Does the public shots endpoint have a
> documented game/date filter beyond the current OpenAPI surface?
>
> What should be treated as a stable possession/event identifier, and which
> clock/coordinate frames and terminal-possession exclusions apply? We will
> preserve source differences and will not treat agreement between parsers of
> the same NBA events as independent ground truth.

No provider message, purchase, paid API call or authentication change was made.
The user can supply a provider reply by local path; credentials are unnecessary.
