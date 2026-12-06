# Player card concept and data contract

Every card represents an identifiable player and a versioned edition. Season, team-season and career editions use the corresponding publication keys. The card design should use original branding, layout, icons and artwork. A first presentation can use original typography and basketball motifs while image, likeness, trademark and publication rights are reviewed for each asset and distribution channel.

| Contract section | Proposed fields and meaning |
|---|---|
| Identity | `schema_version`, `card_id`, `edition_id`, `edition_kind`, `player_id`; optional team and season keyed to edition kind, and a specific competition. |
| Snapshot | `publication_schema_version`, `snapshot_utc`, data manifest hash, source/provenance references and coverage. |
| Descriptive metrics | An array of metric IDs and publication relation keys. Each entry includes a unit, eligibility, missingness and sample or attempt denominator. A display value, when cached, carries the source and calculation version. |
| Relative attributes | Optional attribute ID, status, method ID/version, reference population ID, eligibility, value and scale. Require an approved method before a value is available. |
| Model estimates | Optional ability ID, status, model/version, training snapshot, target, value, interval and uncertainty interpretation when estimated. |
| Gameplay | Optional archetype, signature ability identifiers and text, energy requirements, strengths, trade-offs, chemistry/synergy and ruleset version. Gameplay data records designed effects separately from statistical evidence. |
| Presentation | Template and art IDs/versions, asset provenance, attribution and license status. Track permitted media, use scope, expiry and required credits when established. |

The approved foundation is stable identity, explicit edition and evidence scope, original presentation, and distinct sections for evidence and gameplay. The schema above is a design contract. HP, ATK, DEF, energy, cost, SPD, AST, REB, CTRL, archetypes and signature abilities are provisional ideas. Durability requires opportunity and availability evidence. Defense and mobility require reliable observations or validated models. Box-score assists and rebounds can appear immediately as descriptive metrics.

Suggested attribute states are `unavailable`, `ineligible`, `observed`, `derived` and `estimated`, with a reason for unavailable or ineligible entries. An unavailable value is null. Publish uncertainty appropriate to the method, such as a documented interval for an estimate. Designed rarity belongs to presentation or gameplay, independently of playing ability.

Before releasing art, document the rights basis for photography or generated likeness, team and league marks, and the underlying data. Track clearance separately for web display, downloadable cards and any later commercial use.
