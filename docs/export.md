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

The bundle id `com.example.treasuretides` is a placeholder. The macOS build is ad-hoc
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

## Logo, splash screens and app icon

The owner's art lives in `assets/branding/`:

| File | Size | Used for |
|------|------|----------|
| `logo_source.png` | 1536x1024, transparent | The source: title lockup on the left, ship badge on the right. Never edited by hand. |
| `logo_title.png` | 962x870 | Title logo: Godot boot splash, web loading page (Godot exports it as `index.png`), iOS launch image @3x |
| `logo_title_2x.png` | 640x579 | iOS launch image @2x (the same logo scaled down) |
| `icon_badge.png` | 502x522 | Trimmed badge, kept for reference |
| `../presentation/app_icon.png` | 1024x1024, opaque | App icon (`config/icon`), cut from the badge on its sky blue so there are no transparent corners (iOS requires that) |

Splash background is ocean blue #144775 (the start panel colour) in `project.godot`
(`application/boot_splash/*`), the iOS preset (`storyboard/*`) and `tools/web_shell.html`
(the web preset's custom HTML shell: Godot's default shell with the logo, progress bar
and error box restyled; the status and progress logic is unchanged).

To swap in a new logo: replace `logo_source.png`, crop the title lockup and the badge again
(Godot `Image.get_region` in a headless `-s` script works; remove pixels with alpha below
0.1), save `logo_title.png` and `icon_badge.png`, make `logo_title_2x.png` at 640 px wide, cut
`app_icon.png` as above, then run `godot --headless --path . --import` and
`tools/export_all.sh`. If the title's size changes, no setting needs editing; the splash scales to fit.

Resolution limit: the badge is only about 490 px wide in the source, so the 1024 px app
icon is an upscale and looks soft. Ask for a 1024 px (or larger) badge when the art is redone.
The iOS export logs `WARNING: Property not found: application/boot_splash/fullsize`
(from `core/config/project_settings.cpp`). It appears the same with and without a
`boot_splash/fullsize` line in `project.godot` (tried in 4.7.2), and the export still succeeds.
It is not from `export_presets.cfg`. We left it as it is.
