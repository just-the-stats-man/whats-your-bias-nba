# What to collect next

## 1. Link pre-shot actions to possessions

The best next dataset is an **event-level possession and touch log** for the same regular season. It should cover makes, misses, passes, shooting fouls and turnovers. This would distinguish shot creation from finishing and provide the opportunity counts needed for several move families and support effects at once.

Start with the existing `possession_events` bridge. It links **173,794 of 210,371** certified attempts (82.6%). The remaining 36,577 stay outside possession analyses. The [verification script](../../scripts/verify_moves.R) recounts these links. Preserve the broader shot layer. Do not require possession certification to measure a shot label.

Every new row needs source revision and event ID, game, period, clock and sequence, offense and defense, player and team keys, possession ID, touch ID, start/end time, action and result, linkage confidence and the reason for any missing field. Retain both game clock and shot clock, including resets. Add ball and player locations with a documented frame. Link each originating action to its outcome and allow multiple actions per shot without duplicating the attempt.

| Priority within the log | Existing evidence | Minimum additions and testable quantity |
|---|---|---|
| Driving attacks | Explicit driving layups, dunks and floaters can describe finishes. | Start and end coordinates, paint entry, dribbles, handler, drive start time, action end, pass receiver, shooting foul, linked FT and turnover IDs. Estimate shots, passes and points per qualifying drive. |
| Movement threes | Three-point value, location, some running and pull-up tags. | Catch/pass time and IDs, dribbles, release time, shooter path, displacement and speed before catch and release, screen or handoff linkage. Measure attempts from movement versus stationary catches, including misses. |
| Post-up scoring | A hook or turnaround is a finish. | Post entry and exit, touch location, back-to-basket or coded post action, matchup, help/double, kick-out, foul, turnover and subsequent shot. Estimate points per post touch and separate direct finishes from pass-outs. |
| Second chances | Explicit putbacks and tips are distinguishable. | Rebounder, team control, rebound type and location, prior miss, time to release, intervening pass or dribble and resets. Validate tips and putbacks against a reviewed sample before broadening either definition. |

First audit a sample spanning teams, months, makes, misses and ambiguous labels. Compare two reviewers, report ambiguous shares and agreement by family, and evaluate linkage failures by shooter and outcome. Reconcile action endpoints against certified totals and retain unmatched rows. A timestamp-only match is inadequate when events share a clock. Keep aggregate season summaries at their native grain.

## 2. Add screen, contest and disruption events

| Use | Required fields and denominator |
|---|---|
| Screens and support | Screener, user, screen time/location, on/off-ball flag, slip, contact, handoff, roll/pop, coverage, pass chain, secondary pass, ensuing shot or turnover. Include unsuccessful screens and possessions without a shot. Count advantages or teammate opportunities per screen. |
| Defender proximity | Release and catch timestamps, shooter and closest defender IDs and positions, measured distance and units, closing speed, contest flag and alignment error. Separate nearest defender, primary assignment and help. Compare conversion across pressure bands only where both outcomes have measured coverage. |
| Defensive disruption | On-ball assignment intervals, switch/help, deflection actor and time, affected pass, loose-ball recovery, charge, forced turnover and subsequent possession. Count chances faced, including actions with no disruption. Validate responsibility separately from proximity. |

## 3. Expand validated lineup exposure

Reuse certified five-player stints, overlapping lineups and fully contained possession links. Add verified substitution order at tied clocks, both five-player units at action boundaries, possession role, score margin, opponent, pace, home/rest context and availability. Track joint and separate possession counts with opponent strength. Estimate interactions only with adequate overlap, regularization and held-out games. A lineup differential alone cannot award synergy.

## 4. Calibrate physical profiles and gameplay separately

Use dated measurements with units and source quality for height, mass, wingspan and standing reach. Missing measurements should leave style unknown. For capacity, study repeated stint length, rest, playing load and recovery. For action cost, link movement, accelerations, contact and touch burden to individual actions. Validate scores across games before playtesting independent gameplay costs and damage.

## Parallel quality work

Review the 51 excluded games and 60 discordant player-games individually, prioritizing December and the teams with the largest gaps. Seek corrected event revisions or verified scorer links. Preserve existing certification and require all production checks before any future change. A second season with fixed rules can test reliability and whether putback volume thresholds need family-specific calibration. No paid feed or historical rerun is needed for the present results.
