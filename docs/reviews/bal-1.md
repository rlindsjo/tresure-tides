# BAL-1: balance re-run after merchant rework and AI changes

Run in the worktree, difficulty normal, 4 captains, default seed. No constants changed.
Deviation from the task: the 10 and 15 minute modes use **100 voyages** (not 200). A 200-voyage run of those modes exceeded one hour of wall time and was stopped; 5 minutes used 200 voyages (about 30 min).

```
== 5 min, 200 voyages
personality  slots   win% avg fleet max fleet banks/5min   trade   raid   other
bully          160  21.9%      1.10         2       8.24    33.8    2.6    30.1
explorer       160  34.1%      1.30         2       4.83    43.8    0.8    22.5
opportunist    160  31.6%      1.17         2       7.39    35.5    4.4    27.5
trader         160  24.1%      1.15         3       6.08    38.0    1.3    25.6
turtle         160  13.4%      1.17         3       9.15    34.1    2.1    26.3
last place banks 46.0% of first place

== 10 min, 100 voyages
bully           80  27.5%      1.18         2       6.86    65.9    5.9    46.3
explorer        80  27.5%      1.31         3       3.04    88.6    2.5    24.7
opportunist     80  22.5%      1.18         2       5.38    68.8    8.7    37.0
trader          80  25.0%      1.15         3       5.19    74.2    2.5    40.6
turtle          80  22.5%      1.16         3       7.91    64.9    4.1    41.9
last place banks 41.9% of first place

== 15 min, 100 voyages
bully           80  26.2%      1.19         2       6.49    97.8    7.3    64.1
explorer        80  36.2%      1.35         3       2.87   138.2    2.9    32.6
opportunist     80  20.0%      1.15         2       4.99   100.9   10.8    49.8
trader          80  23.8%      1.14         3       4.70   108.1    2.9    55.2
turtle          80  18.8%      1.20         3       7.64    96.8    5.8    58.8
last place banks 37.6% of first place
```

## Against the targets
- No personality above 40% wins: **met** in all modes (explorer 36.2% at 15 min is highest). Baseline missed (explorer 42-48%).
- Raiders win most 5 min voyages: **met** (bully + opportunist 53.5%). At 10 min neither style above 60%: **met**.
- Traders win most 15 min voyages: **missed** (trader 23.8%, bully 26.2%, explorer 36.2%).
- 3 to 6 banks per 5 min: **missed** for bully (6.5-8.2), turtle (7.6-9.2), opportunist at 5 min (7.4), trader at 5 min (6.1); explorer slightly low (2.9 at 15 min). Baseline was 16-20, so much improved.
- Last place at least 40% of first: **met** at 5 and 10 min (46.0%, 41.9%), **missed** at 15 min (37.6%).
- Fleets grew from 1.0 to 1.1-1.35 average (max 3); raid income now 1-11 vs about 1 in the baseline.

## Outcome
No tuning attempted: each check costs 30 to 90 minutes of simulation, and the misses (bank cadence of bully/turtle, trader strategy at 15 min, 15 min catch-up) look like AI or catch-up behaviour more than one constant. Handed to the owner via questions.md.
