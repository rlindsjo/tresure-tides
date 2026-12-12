# M2d review log

## M2d-T1 spec (full-opus, Opus reviewer)
17 defects found in `docs/specs/m2d.md` (4 high). All accepted and applied:
the decisions entry, distance fields through `Passability`, harbour dock
candidates and `DockFit` order, T2 scope and replays (all four re-record in
T2), layering of `SALVAGE_WORK_TICKS`, T2 helpers, dig example, retired
validator rules, closed piers, docks as path ends, stop-cell capacity, island
spacing, home dock order, no open-mask cache, AI snapping, orders, names, T4
reuse. Inline fixes plus a binding "Amendments" section at the end of the spec.
The amended text was not re-reviewed (docs only).

## M2d-T2b map layer (full-opus, Opus reviewer)
Retry of M2d-T2: merged `m2d-t2` and `main`; implementer (Sonnet) re-recorded
all four replays (stale map format and changed generator) and fixed a
`test_voyage_bonuses_hooks` fixture whose access cells fell inside the buffer.
Review verdict: merge. Spec checks pass; generator attempts over 1,000 seeds
mean 1.00, max 2. Mutation probes: 5 of 6 caught; missed: dock routing
through itself (distance field).
1. should-fix: "dock does not join two seas" tests never exercise the path-end
   rule (probe 6 missed). Fixed: 3-wide-channel dock test for NavGrid and
   DistanceField.
2. should-fix: home piers not validated (straight, attached, length), harbour
   piers lack length check. Fixed with validator problem tests.
3. nit: site placer pier test never placed a pier. Fixed (forced pier).
4. nit: validator "no boat path" branch untested, test misnamed. Fixed.
5. nit: NavGrid dock-entry picks by cell count; comment added; blank line.

## M2d-T2 loop round
The work was already on main via the M2d-T2b retry above. This round only ran
`tools/test.sh` (1915 passing, ALL CHECKS PASSED) and closed the row. No new code.
