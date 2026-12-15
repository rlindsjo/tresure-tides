# BAL-5: 15 min catch-up check

Outcome: **done, no tuning needed.** With BAL-4 (treasure respawn) in, the 15 min targets from the owner decision of 2026-12-12 (option B) already hold. No code change, so no review round.

Run: `tools/simulate.sh --voyages 100 --modes 15`, normal difficulty, default seed, on branch `bal-5` (main plus BAL-4).

| personality | win% | banks / 5 min |
|---|---|---|
| bully | 19.4 | 6.17 |
| explorer | 31.9 | 2.86 |
| opportunist | 23.1 | 5.02 |
| trader | 29.4 | 4.97 |
| turtle | 21.2 | 7.18 |

- Last place banks 41.2% of first on average (target about 40%; was 37.6% before BAL-4).
- No personality above 40% (highest: explorer 31.9%). Raiders (bully + opportunist) 42.5%, traders (trader + turtle) 50.6%, both under 60%.
- Turtle banks 7.18 per 5 min, inside the 3 to 8 target and below the 7.64 of the BAL-1 baseline.
- Explorer banks 2.86 per 5 min, just under the 3 floor (it explores and claims instead). Not tuned; judge in Playtest 2.
- Only 100 voyages (80 slots per personality), so differences of a few points are noise.
