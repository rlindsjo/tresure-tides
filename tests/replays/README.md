# Replays

Replay format version 2: every ship command carries `ship_id` (a captain's
starting ship has id captain id + captain count). Version 1 files are refused
by `Replay.from_dict` (`Replay.format_error` says why) and are not migrated;
re-record them. Each `*.json` file is a recorded voyage: map source, sim seed, duration, ship
classes, every command, the expected final state hash and per-captain value
and place, plus `recorded_with` (Godot version) and `recorded_because`.
`tests/unit/sim/test_replays.gd` runs every file here.

The `map` field is either the full SeaMap dict, or
`{"generator": "v1", "seed": N, "captain_count": C}`, which is built with
`MapGenerator`. `m1_generated_map.json` uses the generator form, so a change to
the generator changes that file's expected hash; re-record it with
`--generated` and a reason (below).

The expected hash depends on the exact rules and float formatting of the
build. Whenever a rule change alters a voyage on purpose, the hash and results
must be regenerated and the diff reviewed to confirm the change is intended.
Regeneration needs a reason, and an entry in `docs/decisions.md` or the
milestone's review log saying why the voyage changed:

    godot --headless --path . --script tools/record_replay.gd -- --reason "why"
    godot --headless --path . --script tools/record_replay.gd -- --reason "why" --rerecord tests/replays/<file>.json

The generated replay is regenerated with `... -- --reason "why" --generated`; its script is
`ScriptedVoyage.generated_commands`, written against the map's site data.

`m2b_fleet.json` (a player buying a second sloop) is regenerated with `... -- --reason "why" --fleet`; its script is
`FleetVoyage.commands` (tests/fixtures/fleet_voyage.gd).

Since M2c (shore loot) the scripts sail to landing cells: wreck and beach-crate
landings and the treasure `access` cell. A ship works (salvage, fetch, dig) only
when it is stopped exactly on the landing cell, so a script that ends its
sail_to one cell off does nothing. Fish points are taken by sailing over them.
All three replays were re-recorded for M2c (T2 maps, T3 rules); the old and new
per-captain results and the reasons are in `docs/decisions.md` (M2c-T5 entry).

The first form rewrites `m1_basic_loop.json` from
`tests/fixtures/scripted_voyage.gd`; the second re-runs a file's own map and
commands. Both print the old and new results per captain before writing.
Files are written with tab indent and sorted keys so diffs are readable.

`m3_ai_voyage.json` (three AI captains and an idle human, M3-T11) is regenerated with `... -- --reason "why" --ai`; the commands are the ones the AI issued (`AiVoyageScript`, tests/fixtures/ai_voyage.gd), so an AI change makes a re-record necessary only if you want the file to show the new AI; the replay itself plays back without any AI.

Four M4 replays (M4-T6) are AI voyages (`M4Voyages`, tests/fixtures/m4_voyages.gd; recorded with `... -- --reason "why" --m4 <name>`, played back without the AI): `m4_sprint_fog` (Sprint, fog bank), `m4_standard_reveal` (Standard, treasure reveal, a bottle pickup), `m4_long_tailwind` (Long haul, tailwind lanes), `m4_standard_serpent` (Standard, serpent swallowing a crate). Sim seeds come from `tools/scan_m4_seeds.gd` (first seed from 1 whose normal event plan has the kind and whose run shows the wanted occurrence); no event override. `test_replays.gd` asserts every mode and event kind is covered.
