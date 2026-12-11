#!/usr/bin/env bash
# AI-vs-AI voyage simulation (spec M3 T12): headless all-AI voyages per mode, then
# win rate and fleet size per personality, banks per 5 minutes, trade versus raid
# income and last place as a share of first place. See tools/simulation.gd.
# Usage: tools/simulate.sh [--voyages N] [--seed S] [--difficulty easy|normal|hard]
#        [--modes 5,10,15] [--captains N] [--personalities a,b,c,d]
#        tools/simulate.sh --economy   (harbour economy, 20 sessions, 5 to 8 h to full upgrade)
# Env: GODOT=/path/to/godot overrides the Godot binary.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
exec "$GODOT" --headless --path . --script tools/simulate.gd -- "$@"
