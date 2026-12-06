# Sprint 2 historical prototype

Sprint 2 starts at Sprint 1 commit `b832948`. [Sprint 1 draft PR](https://github.com/just-the-stats-man/whats-your-bias-nba/pull/1) targets `main` and has passing [offline CI](https://github.com/just-the-stats-man/whats-your-bias-nba/actions/runs/47612846698). The schedule repair takes effect after a merge. Local App Control can intermittently block an unsigned pinned DLL. Frozen Parquet supports the product independently of the warehouse writer. The current-season edition remains a review candidate.

## Local launch

From the repository root with R 4.6.0 and the installed project library:

```powershell
Rscript scripts/setup.R
# Optional when the validated snapshot is at a different path.
$env:WYB_PUBLICATION = 'data/processed/publication/sprint1-production'
Rscript scripts/run_product.R 3838
```

Open [the local app](http://127.0.0.1:3838/). Select an edition or use the Compare tab. The app checks manifest schema, row counts, timestamps and hashes at startup and uses the loaded Parquet data for all requests. The dataset holds league-wide information, with a featured Lakers group and Denver control. Team scope selects the recorded game box team. Career means the available game history through 2024–25. League distributions use only the validated 2024–25 regular-season reference population and the metric-specific flags. Team-edition markers are shown against combined-season reference values and do not receive ranks.

If the publication directory is unavailable, build it from the frozen Parquet export using the [publication contract](publication.md) and set `WYB_PUBLICATION` to that output. A clean clone needs that separately retained historical input. Product tests run with synthetic fixtures.

```powershell
Rscript scripts/render_product.R
quarto render articles/luka-after-trade.qmd
```

The renderer writes `data/processed/product/sprint2/collection.html`, `profile.html`, card PNG files, `luka-trade.png` and a short non-looping `luka-trade.gif`. The article renders to `articles/luka-after-trade.html`. Static previews and the live profile use the same card component and metric selection. PNG exports use the same card data and frame palette. The GIF reveals groups of observed appearances in order. Header summaries describe the entire stint, including during the animation.

## Design and rights

Court Arc uses a geometric court, basketball seams, foil accents and speed lines. Typography, palettes, symbols, edition color, spacing and chart colors originate in `config/product_tokens.json`. The identically structured editions vary in color and cosmetic rarity. Card attributes and character sections use explicit pending states. See [card concept](player_cards.md) and [attribute methodology](attribute_methodology.md).

Art is original CSS and R geometry. It uses no player image, likeness reproduction, team logo or third-party card asset. Names, franchise abbreviations and statistics identify the edition and its observations. Source licenses and attribution remain attached to the snapshot. The local previews are private prototypes. Review data distribution, marks and likeness rights before a public or commercial release.

## Current-season exception review

The December 5 Pacific refresh uses SportsDataverse commit `e0a298fb40617be1a6598740c3a70212fbfeb4cb` and Kaggle `v567`. The admitted archive and comparison benchmark both reach December 4, 2026. All four retrieved SportsDataverse files matched the workflow's registered SHA-256 hashes. The archived inventory contains 327 eligible games across 30 teams and admits 326. This confirms the dated artifact cutoff. A fresh scheduled run should compare both provider watermarks and the latest completed league schedule before a live release.

The missing November 18 Lakers–Utah game (`401910017`) has schedule, team-box, player-box and PBP records. At 10:05 in the source period clock, event `401910017392` credits a non-shooting, non-scoring technical foul to Austin Reaves. ESPN player ID `4066457` is absent from the supplied player-box roster. The current validator cannot establish an event actor link from that roster. Technical fouls can involve people absent from the box. This row alone does not establish participation or authorize inserting a player or publishing a recovery. The Lakers game coverage denominator remains short by one admitted game.

| Game ID | Date | Team key | Metric | Canonical | Benchmark |
|---|---|---|---|---:|---:|
| 401909090 | Oct 20 | espn:25 | Player turnovers | 10 | 11 |
| 401909096 | Oct 23 | espn:10 | Assists | 24 | 25 |
| 401909852 | Oct 23 | espn:23 | 3PA | 32 | 31 |
| 401909858 | Oct 24 | espn:6 | FGA | 87 | 88 |
| 401909277 | Oct 30 | espn:30 | Player turnovers | 11 | 10 |
| 401909917 | Nov 2 | espn:26 | 3PA | 33 | 34 |
| 401909953 | Nov 9 | espn:30 | Player turnovers | 13 | 14 |
| 401910055 | Nov 29 | espn:19 | Player turnovers | 19 | 20 |

The eight differences are one count each and have no points disagreement in the stored checks. FGA affects FG%, eFG% and approximate TS%. 3PA affects 3P% and attempt volume. Assist and turnover disagreements affect the corresponding totals and rates. The compared grain is team-game and does not independently identify a corresponding individual player correction. Preserve both observations and disclose or withhold affected current-season statistics until reviewed. Any future actor exception needs a separate, auditable eligibility rule for non-participation events.

The refresh workflow accepts an explicitly reviewed archive commit and benchmark version. Its normal schedule still resolves the latest configured feeds. A pinned replay operates on the selected season in a separate Actions checkout.
