# BAL-3: trader strength and 15 minute catch-up

Outcome: **NEEDS_OWNER**. After two tuning rounds trading still does not win most 15 minute voyages. No code change is merged.

## How it was measured
100 voyages per mode, normal difficulty, 4 captains, default seed. A scratch driver ran `Simulation.run_voyage` in parallel with the same seeds and personality rotation as `tools/simulate.sh` (its untouched run reproduces the BAL-1 15 minute table exactly), and added per-personality diagnostics.
"Traders" = Trader + Turtle, "raiders" = Bully + Opportunist, Explorer neither (`docs/specs/m3.md`).

## Why Explorer outperforms trading (15 min, per voyage)
| | value | island income | merchant payouts | claims | ports | time on claim orders |
|---|---|---|---|---|---|---|
| Explorer | 174 | 62 | 76 | 95 | 3.2 | 65% |
| Trader | 166 | 30 | 78 | 50 | 2.1 | 43% |
| Turtle | 161 | 28 | 69 | 51 | 2.1 | 40% |

- Explorer's lead is island income: it takes islands back far more often and holds about one more port. Merchant payouts are about equal for everybody.
- Port safety barely separates anyone (86 to 93 of 100), and raiding is a small share of income.
- The AI values a claim as if the island were held until the voyage ends (up to 45 gold), so claiming outweighs other options for every personality. Claim weights changed behaviour little.
- Weight changes move single personalities by a few points; much of that is within the noise of 40 to 80 voyages per personality.

## Catch-up finding
A map has one treasure spot per map piece plus 1 or 2, and spots never respawn. A catch-up bottle only reveals a spot, so late in a long voyage it can have nothing to give. AI captains spend about 1% of their time on bottles.

## Rounds (15 min, win%)
| | bully | explorer | opportunist | trader | turtle | last / first |
|---|---|---|---|---|---|---|
| main (BAL-1) | 26.2 | 36.2 | 20.0 | 23.8 | 18.8 | 37.6% |
| round 1 | 26.2 | 51.2 | 13.8 | 18.8 | 15.0 | 41.0% |
| round 2 | 25.4 | 34.2 | 24.4 | 20.4 | 20.6 | 41.5% |

Round 1 (weights): trader `distance_k` 1.0 to 0.6, `claim` 1.6 to 2.0, `expansion` 1.5 to 2.0; explorer `distance_k` 0.6 to 1.0, `claim` 1.0 to 0.1, `expansion` 1.0 to 0.5; turtle `distance_k` 1.2 to 0.7, `risk` 1.5 to 1.0, `claim` 1.2 to 1.6. Explorer claimed less, looted more and broke the 40% cap. Not committed.

Round 2 (commit 5503c5e on branch `bal-3`, reverted): `OptionScorer.claim_value` counts at most 120 s of holding (`CLAIM_HOLD_CAP_S`, new); trader `distance_k` 1.0 to 0.6. `tools/test.sh` passed (1997 tests).

Round 2 at the other modes:

| mode | bully | explorer | opportunist | trader | turtle | last / first | banks per 5 min, low to high |
|---|---|---|---|---|---|---|---|
| 5 min | 18.8 | 36.2 | 39.4 | 16.2 | 14.4 | 46.3% | 4.9 to 9.5 |
| 10 min | 20.6 | 33.8 | 26.9 | 21.9 | 21.9 | 43.0% | 3.7 to 8.7 |
| 15 min | 25.4 | 34.2 | 24.4 | 20.4 | 20.6 | 41.5% | 3.0 to 8.3 |

Round 2 meets the 40% cap, the 5 and 10 minute style targets and catch-up, but Turtle banks more than 8 times per 5 min in every mode (main: 9.15, 7.91, 7.64), so it moves 10 and 15 min out of range.

Exploratory screens (50 voyages, weights overridden at run time, not committed) put Trader between 22.5% and 30% at 15 min; none made traders win most.

## Review
No code is merged, so there was no review round.
