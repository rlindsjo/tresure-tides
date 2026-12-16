# Export builds

Presets live in `export_presets.cfg`: `macos`, `windows`, `linux`, `web` and `ios`.
Android is skipped for now (owner decision 2026-12-16).

## Build

Install the export templates for Godot 4.7.2 once (Godot editor: Editor > Manage
Export Templates), then from the repo folder:

```sh
tools/export_all.sh            # every preset
tools/export_all.sh web macos  # only these
```

Output goes to `build/<preset>/` and logs to `build/logs/`, both git-ignored. Each
build empties its own `build/<preset>/` first, so keep nothing of your own there.

The bundle id `com.example.treasuretides` and the icon `presentation/app_icon.png`
(made from a CC0 Kenney ship sprite) are placeholders. The macOS build is ad-hoc
signed and not notarised: it runs on this Mac, but Gatekeeper will warn on others.

## Web

The build is single-threaded, so any static file server works:

```sh
python3 -m http.server 8060 --directory build/web
```

Open http://localhost:8060. Opening `index.html` as a file does not work.

## iOS, on a phone

Needs a Mac with Xcode and an Apple ID (a free one is enough for your own phone).

1. Build with your team id, which is only written into the git-ignored project:
   `TT_APPLE_TEAM_ID=XXXXXXXXXX tools/export_all.sh ios`
   The `ios` preset fails if the id could not be written into every place.
   Without it the project has the placeholder `TTPLACEHLD`; pick your team in step 3.
2. `open build/ios/TreasureTides.xcodeproj`
3. Select the TreasureTides target > Signing & Capabilities, tick "Automatically
   manage signing" and choose your team. If Apple says the bundle id is taken,
   change it to one of your own.
4. Connect the phone, trust the Mac, enable Settings > Privacy & Security >
   Developer Mode on the phone, choose the phone as run destination and press Run.
5. With a free Apple ID, the first launch needs Settings > General > VPN & Device
   Management > trust your developer certificate, and the app expires after 7 days.

A rebuild replaces `build/ios/`, including changes made in Xcode.
