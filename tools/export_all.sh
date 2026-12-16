#!/usr/bin/env bash
# Builds the export presets in export_presets.cfg, headless, into build/<preset>/.
#
#   tools/export_all.sh              every preset
#   tools/export_all.sh web macos    only the named presets
#
# Env: GODOT=/path/to/godot     overrides the Godot binary.
#      TT_TEMPLATES_DIR=<dir>   overrides where the export templates are looked for.
#      TT_APPLE_TEAM_ID=<id>    written into the generated (git-ignored) Xcode project
#                               instead of the placeholder team id.
# Logs are kept in build/logs/<preset>.log. Exits non-zero if any preset fails.
set -euo pipefail

cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
ALL_PRESETS=(macos windows linux web ios)
TEAM_PLACEHOLDER="TTPLACEHLD"

die() {
    echo "ERROR: $*" >&2
    exit 1
}

# The file or folder that must exist, non-empty, for a preset to count as built.
artifacts_of() {
    case "$1" in
        macos)   echo "build/macos/TreasureTides.app/Contents/Info.plist" ;;
        windows) echo "build/windows/TreasureTides.exe" ;;
        linux)   echo "build/linux/TreasureTides.x86_64" ;;
        web)     echo "build/web/index.html build/web/index.wasm build/web/index.pck" ;;
        ios)     echo "build/ios/TreasureTides.xcodeproj/project.pbxproj build/ios/TreasureTides.pck" ;;
    esac
}

export_path_of() {
    case "$1" in
        macos)   echo "build/macos/TreasureTides.app" ;;
        windows) echo "build/windows/TreasureTides.exe" ;;
        linux)   echo "build/linux/TreasureTides.x86_64" ;;
        web)     echo "build/web/index.html" ;;
        ios)     echo "build/ios/TreasureTides.xcodeproj" ;;
    esac
}

presets=("$@")
[ "${#presets[@]}" -gt 0 ] || presets=("${ALL_PRESETS[@]}")
for p in "${presets[@]}"; do
    [ -n "$(artifacts_of "$p")" ] || die "unknown preset '$p'. Choose from: ${ALL_PRESETS[*]}"
done

command -v "$GODOT" >/dev/null 2>&1 || die "Godot binary '$GODOT' not found. Install Godot 4 or set GODOT=/path/to/godot."

team_id="${TT_APPLE_TEAM_ID:-}"
if [ -n "$team_id" ] && ! [[ "$team_id" =~ ^[A-Z0-9]+$ ]]; then
    die "TT_APPLE_TEAM_ID must contain only A-Z and 0-9."
fi

# "4.7.2.stable.official.abc123" -> "4.7.2.stable"
version="$("$GODOT" --version | tail -n 1 | sed -E 's/^([0-9.]+\.[a-z]+[0-9]*).*/\1/')"
if [ "$(uname)" = "Darwin" ]; then
    default_templates="$HOME/Library/Application Support/Godot/export_templates/$version"
else
    default_templates="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$version"
fi
templates="${TT_TEMPLATES_DIR:-$default_templates}"
if [ ! -f "$templates/version.txt" ]; then
    die "Export templates for Godot $version are missing (looked in: $templates).
Install them in the Godot editor: Editor > Manage Export Templates > Download and Install."
fi

mkdir -p build/logs
touch build/.gdignore  # keep Godot from scanning build output as project files

if ! "$GODOT" --headless --path . --import >build/logs/import.log 2>&1; then
    tail -n 40 build/logs/import.log >&2
    die "import failed (build/logs/import.log)"
fi

failed=0
for p in "${presets[@]}"; do
    log="build/logs/$p.log"
    dir="build/$p"
    # Start empty, so that an artifact from an earlier build cannot pass for this one.
    mkdir -p "$dir"
    find "$dir" -mindepth 1 -delete
    reason=""
    status=0
    "$GODOT" --headless --path . --export-release "$p" "$(export_path_of "$p")" >"$log" 2>&1 || status=$?
    if [ "$status" -ne 0 ]; then
        reason="godot exited $status"
    elif grep -qE "SCRIPT ERROR|Parse Error|Failed to load script|Failed to compile|Project export for preset .* failed" "$log"; then
        reason="errors in export output"
    else
        for f in $(artifacts_of "$p"); do
            [ -s "$f" ] || { reason="missing $f"; break; }
        done
    fi
    if [ -z "$reason" ] && [ "$p" = "ios" ] && [ -n "$team_id" ]; then
        rewritten=0
        while IFS= read -r -d '' f; do
            if sed "s/$TEAM_PLACEHOLDER/$team_id/g" "$f" >"$f.tmp" && cat "$f.tmp" >"$f"; then
                rewritten=$((rewritten + 1))
            else
                reason="could not write the team id into $f"
            fi
            rm -f "$f.tmp"
        done < <(grep -rlI --null "$TEAM_PLACEHOLDER" "$dir" || true)
        if [ -z "$reason" ] && [ "$rewritten" -eq 0 ]; then
            reason="TT_APPLE_TEAM_ID is set but no file with $TEAM_PLACEHOLDER was found"
        elif [ -z "$reason" ] && grep -rqI "$TEAM_PLACEHOLDER" "$dir"; then
            reason="$TEAM_PLACEHOLDER is still in $dir"
        fi
    fi
    if [ -z "$reason" ]; then
        echo "OK   $p  $(export_path_of "$p")"
    else
        echo "FAIL $p  $reason (see $log)"
        failed=1
    fi
done
exit "$failed"
