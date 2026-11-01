# Tracking pilot: purchase remains on hold

Rechecked **2026-10-31**. The user conditionally authorized one month of PBP
Stats Tracking Access, **at most $10 USD before applicable taxes**, and will
purchase/activate it personally. This does not authorize an agent purchase,
another subscription, paid API calls, wallet top-ups, or automatic overages.
The conditions below have **not all been established**. Do not purchase yet.

## Evidence and remaining questions

| Condition | Public evidence inspected | Conclusion / required confirmation |
|---|---|---|
| Price and tier | [Official Patreon membership page](https://www.patreon.com/pbpstats/join) lists **PBP Stats Tracking Access, $10/month**, separately from the $2 Supporter tier. | Advertised price confirmed. Actual checkout, taxes, billing date and one-month access still require the user's review. |
| NBA seasons and metrics | [Tracking home page](https://tracking.pbpstats.com/) describes closest-defender distance, pre-shot dribbles and ball-holding duration filters, filtered game logs, team/player/opponent tracking summaries and NBA matchup summaries. Separate hand annotations include catch-and-shoot/wide-open threes, passer/pass position, shot-clock time and rebounder position. | Metric families advertised; **exact earliest/latest seasons, season types, per-metric completeness and update schedule unknown**. NBA upstream tracking availability is not proof of this service's coverage. |
| CSV identifiers and granularity | Public navigation advertises [shooting CSV export](https://tracking.pbpstats.com/stats-nba-tracking-shot-export), [general tracking CSV export](https://tracking.pbpstats.com/stats-nba-tracking-export), and [matchup export](https://tracking.pbpstats.com/stats-nba-matchup-export). Shooting exports, shot list and game logs redirect to Patreon login. | Export capability advertised, but **actual headers, native game/player/team IDs, observational unit and missingness labels unverified**. Need a redacted header/dictionary and representative sample before purchase. |
| Local retention after cancellation | No provider-specific public grant was found in the inspected home page, creator profile/about page or Patreon tier listing. | **Unknown.** Need explicit written permission to keep lawfully exported snapshots and continue authorized use after cancellation, including any duration/deletion limits. |
| Modeling and derived publication | [Patreon's platform terms](https://www.patreon.com/policy/legal) describe platform subscriptions and creator ownership; they do not establish a Tracking dataset research license. | **Unknown.** Need permission for local statistical modeling and publication of derived tables, figures, fitted results and analytical articles, plus attribution, commercial-use and disclosure limits. |
| Automation, bulk and redistribution | No Tracking-specific public export quotas, API entitlement, download rate limits or redistribution grant were found in those inspected pages. | **Unknown; silence is not permission.** Ask separately about manual export limits, full-history exports, scripted downloads/API access, and raw versus derived redistribution. Until answered, no automated retrieval, bulk export or raw redistribution. |

The public home-page HTML also contains explanatory popovers: tracking filters
can be linked to PBP shots, but some matches are partial and may require manual
assignment. Complete shot-by-shot filter data is conditional on finishing that
linkage for the selected scope. This is evidence **against assuming universal
event-level coverage**. It also describes expected FG% calculated from filter
averages; that is a modeled metric, not an optical measurement. Buckets stay
buckets and partial/ambiguous links stay unresolved. Hand-tracked and upstream
NBA observations need separate provenance. No responsible defender is inferred.

The public pages reviewed do not resolve conditions 1–5 in full. The official
subscription link is provided for reference, **not as a recommendation to
check out now**. No account was created, provider message sent, login attempted,
trial activated, export downloaded or paid request made.

## Confirmation request ready for the user to send

Contact the creator through their [official Patreon profile](https://www.patreon.com/pbpstats).
This text is prepared only; it has not been sent:

> I am considering one month of PBP Stats Tracking Access for a reproducible NBA
> research warehouse. Before subscribing, could you confirm:
>
> 1. Exact NBA seasons and season types for closest-defender filters, dribbles,
>    touch duration, general tracking, matchup data and hand annotations;
>    which are partial, and whether all available history is included at $10.
> 2. A CSV header/data dictionary and small redacted example for each relevant
>    export. Does each row represent a shot, player-game-filter, team-game,
>    matchup or season aggregate? Which stable NBA game, player, team and shot/
>    event IDs are included? How are ambiguous shot links and missing values
>    represented? Can exports select individual games?
> 3. May I keep exported snapshots locally after canceling and continue to use
>    them for the permitted research? Are there expiry/deletion requirements?
> 4. May I fit statistical models and publish derived tables, charts, fitted
>    results and analytical articles, including on a public website? Please
>    specify attribution, commercial-use, aggregation/suppression requirements,
>    and restrictions on publishing model artifacts or outputs. I will not
>    publish restricted raw exports or credentials.
> 5. What limits apply to manual CSVs, bulk/history exports and automated
>    downloads/API access? What raw/derived redistribution and upstream NBA
>    restrictions apply? Can the planned local retention and publication uses
>    be authorized under those upstream conditions?
>
> Please also confirm the billing model, first renewal date and whether
> canceling renewal after payment preserves Tracking-site access for the full
> paid month. My limit is one $10 USD subscription charge before taxes.

Keep the reply and applicable terms privately with their date and SHA-256.
Record permission for retention, modeling, derived publication and raw sharing
separately; do not mark all rights approved from a generic membership receipt.
An answer prohibiting automation can be compatible with a small manual pilot,
provided all necessary manual exports and research rights are confirmed.

## Conditional setup after all important conditions are satisfied

1. Review the provider's written answers and sample export against the proposed
   uses. Record confirmed coverage and any limitations; do not presume that
   every desired metric or season will qualify.
2. The user opens the [official web membership page](https://www.patreon.com/pbpstats/join),
   selects **PBP Stats Tracking Access**, monthly billing, and checks that the
   subscription cost is no more than $10 USD before taxes. Do not select annual
   billing, a higher tier, trial, add-on or extra subscription. Stop if non-tax
   fees or the subscription itself exceed the authorized ceiling.
3. Review the **actual** next charge and access-end dates. Patreon supports
   different billing models; a purchase on the last day of a month must not be
   assumed to grant a month before another charge. Resolve a mismatch before
   paying. The user purchases, retains the receipt privately, and cancels
   renewal within the first paid term after confirming the access implications.
   [Official cancellation instructions](https://support.patreon.com/hc/en-us/articles/360005502572-Cancelling-a-paid-membership)
   and [billing-model differences](https://support.patreon.com/hc/en-us/articles/4407273239693-What-happens-when-I-cancel)
   explain the platform; confirm the Tracking site's own continued access too.
4. Open [Tracking](https://tracking.pbpstats.com/) and use its **Log in with
   Patreon** link with the subscribed account. The user handles sign-in and
   OAuth. No password, session cookie or token belongs in chat, scripts or Git.
5. Export only the agreed small manual sample. Put raw exports and written
   permissions under ignored `data/raw/authorized/pbpstats_tracking/`, not in
   documentation or Git. Use the existing permissioned export importer only
   after reviewing the actual schema, keys and declared row unit. Keep any
   staged database in ignored `data/processed/`; do not open the production
   warehouse with the writing initializer for this pilot.

## Representative pilot once access and rights are activated

Select six games from the confirmed overlap: earliest usable, intermediate and
recent seasons; regular/postseason, an observed overtime game, certified
controls and unresolved shooting games where available. Reuse the pinned local
comparison snapshot described in [the DunkAPI protocol](dunkapi_free_comparison.md)
when it overlaps; otherwise snapshot only the additional selected games through
a read-only connection. Publish the final selected scope before importing.

First inspect a single export, its IDs, units and missing labels. Then ingest
the small agreed sample into a **separate staging database**, preserving raw
bytes, export filters, date, receipt and SHA-256. Verify game IDs against date,
home/away teams and season; verify player mappings against existing reviewed
crosswalks and roster evidence. Names alone do not establish a mapping. Do not
expand aggregates into events or force nonunique clock/shot links.

Measure matched/unmatched/ambiguous observations, additional known context on
verified shots, genuinely additional attempts, contradictory counts, coordinate
definitions, filter completeness and reproducibility. Reconcile FGA/FGM/3PA/3PM
only at compatible units and scope; overlapping filtered aggregates must not be
summed as independent attempts. Report useful aggregate context separately if
individual linkage is unavailable. Separate hand annotations, NBA filters,
modeled difficulty and reconstructions; shared NBA lineage is not independent
verification. A zero gain is a valid result.

No provider-specific observed gain exists yet. The pilot cannot run until the
provider clarifies the unresolved conditions and the user activates access.
No automatic continuation, subscription renewal, background monitor or paid
API overage has been configured.
