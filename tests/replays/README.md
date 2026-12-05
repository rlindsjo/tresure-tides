# Replays

Each `*.json` file is a recorded voyage: map source, sim seed, duration, ship
classes, every command, and the expected final state hash and per-captain
value and place. `tests/unit/sim/test_replays.gd` runs every file here.

The `map` field is either the full SeaMap dict, or
`{"generator": "v1", "seed": N, "captain_count": C}` (loads, but cannot run
until `Replay._generate_map` is wired to MapGenerator).

The expected hash depends on the exact rules and float formatting of the
build. Whenever a rule change alters a voyage on purpose, the hash and results
must be regenerated, and the diff reviewed to confirm the change is intended:

    godot --headless --path . --script tools/record_replay.gd

This rewrites `m1_basic_loop.json` from `tests/unit/sim/scripted_voyage.gd`.
