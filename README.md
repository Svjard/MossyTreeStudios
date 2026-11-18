# Last Hegemon — Godot mobile starter

A **Godot 4.7** starter project for landscape and portrait iPhone/iPad layouts. It opens with the animated **Mossy Tree Studio** storm logo, holds the last frame for **exactly two seconds**, then opens the Last Hegemon starfield menu.

## Install in `~/Projects/LastHegemon` on your Mac

1. Unzip `LastHegemon_Godot_Project.zip` into `~/Projects/` so that `~/Projects/LastHegemon/project.godot` exists.
2. Open Terminal and run:

   ```sh
   cd ~/Projects/LastHegemon
   ./tools/install_sixtyfour.sh
   ```

   The script downloads **the actual Sixtyfour font** (SIL Open Font License) into `assets/fonts/` for Godot to import. No font binary is distributed in this archive. When the font hasn't yet been installed, the project displays a built-in pixel-art title graphic so it remains runnable offline.
3. Launch Godot 4, choose **Import**, and select `~/Projects/LastHegemon/project.godot`.
4. Click **Play Project** (**F5**). See [Testing mobile layouts on desktop](#testing-mobile-layouts-on-desktop) for device sizes.

## Startup sequence

- `scenes/Boot.tscn` is the configured main scene.
- The source GIF is `assets/logo/mossy_tree_storm_original.gif`, and its 12 actual 180-ms frames are exported to `assets/logo/frames/`. (Godot requires static textures for this type of frame animation.)
- The scene shows each frame exactly once, stops at frame 12, **holds that exact frame for 2.0 seconds**, and loads `scenes/MainMenu.tscn`.
- The lightning flash triggers the supplied 16-bit/44.1-kHz mono PCM WAV, subject to the Settings > Enable lightning audio toggle. Use **Skip Intro** or the enter/back button to skip.

## Main menu

- Fullscreen **GPU-based animated starfield shader** (`shaders/starfield.gdshader`) with parallax-like drift and twinkling stars.
- Large **LAST HEGEMON** title in **Sixtyfour** after running the font installer, with an offline fallback title graphic.
- Immediately below the title is a cyan, chamfered **AWAITING CREW COMMAND** status panel drawn by `scripts/command_panel.gd`. The original system-initialized eyebrow, old Fleet Command subtitle, vessel-ID label, and prototype footer are removed.
- Floating spaceship cutout (`assets/ships/ship_dark.png` by default). Both of the supplied renders were turned into transparent cutouts. The Settings screen lets you switch to the bright hull.
- Four usable touch-ready menu buttons: **New Game**, **Load Game**, **Settings**, **Intro**.
- **New Game** lets you create a basic saved mission profile (callsign, difficulty, crew size 1–4). **Load Game** displays that saved profile. These are working scaffolds only; they do **not** claim to implement tactical gameplay.
- Settings now live in their own `Settings.tscn` scene. Settings saves sound-effects and music volume in Godot's `user://` storage. Choose difficulty when creating a mission.

## Code and assets

```text
LastHegemon/
├── project.godot
├── scenes/
│   ├── Boot.tscn
│   └── MainMenu.tscn
├── scripts/
│   ├── boot.gd
│   ├── game_state.gd
│   ├── command_panel.gd
│   └── main_menu.gd
├── shaders/
│   ├── starfield.gdshader
│   └── ship_glow.gdshader
├── assets/
│   ├── audio/lightning_pcm.wav
│   ├── fonts/README.txt
│   ├── logo/mossy_tree_storm_original.gif
│   ├── logo/frames/logo_00.png ... logo_11.png
│   ├── ships/ship_dark.png, ship_white.png
│   └── ui/title_fallback.png
└── tools/
	├── install_sixtyfour.sh
	└── verify_project.py
```

## Online matchmaking with Supabase

1. Create a Supabase project from your dashboard. In the project's
   **Authentication** settings, enable **Anonymous Sign-Ins** so playtesters
   can join without making an account. [Supabase Auth setup](https://supabase.com/docs/guides/auth/auth-anonymous)
2. Open **SQL Editor → New query**, paste the entire contents of
   [supabase/matchmaking.sql](supabase/matchmaking.sql), and click **Run**.
   Run [supabase/mission_setup.sql](supabase/mission_setup.sql) in a second
   query. These scripts create the lobby queue and the shared mission deal.
3. Open your project's **Connect** dialog. Copy its **Project URL** and
   **Publishable key** into [supabase.cfg](supabase.cfg) next to `project.godot`.

   ```ini
   [supabase]
   project_url="https://YOUR-PROJECT-REF.supabase.co"
   publishable_key="sb_publishable_..."
   ```

   Only the publishable key belongs in the client.
   [Supabase API keys](https://supabase.com/docs/guides/getting-started/api-keys)
4. Restart the Godot game. For iOS and Android exports, include `supabase.cfg`
   in **Project → Export → Resources → Filters to export non-resource files**.
   Also enable the **Internet** permission in the Android export preset.
   [Godot export setup](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_projects.html) · [Godot networking](https://docs.godotengine.org/en/stable/tutorials/networking/http_client_class.html)

### Test with two devices

1. On the host, choose **New Game → New Mission**. Enter a call sign, select a
   specialist, set **Total Players** to **3** and **AI Players** to **1**, then
   select **Launch Mission**. The lobby should show **1 / 2 human crew**.
2. On a separate device, choose **New Game → Join Existing Mission**. The
   searching screen checks for open lobbies every four seconds. It joins the
   oldest mission with an open human seat and assigns a temporary call sign.
   The guest can then claim an available Specialist Role. Once everyone has
   a role, both devices open the board with the same targets and their own hands.
3. To check queue order, start a search before either of two hosts creates a
   mission, then create the missions in order while using independent profiles.
   The search should fill the older lobby first. A host can cancel a waiting
   lobby, and a guest can leave to reopen a seat. Disconnected waiting players
   stop holding seats after 60 seconds without a check-in.

A mission with one human and any number of AI players uses the local save flow.
Use two separate devices or desktop OS profiles to test multiplayer, since two
game windows under the same OS profile share the saved player identity.
**Load Game** opens the saved local deal. Reopen an online board through
**Join Existing Mission** while still a member of the crew. Online turns and
chat are future work.

## GitHub Actions mobile builds and releases

**Mobile CI** runs on pushes and pull requests. It checks assets, imports the
Godot project, runs headless gameplay tests, and publishes a debug APK and an
unsigned iOS archive as workflow artifacts. These checks use Godot 4.7.2,
OpenJDK 17, Android target API 36, and Xcode on a macOS 26 runner.
[Godot mobile export](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_projects.html)
· [Google Play target API](https://support.google.com/googleplay/android-developer/answer/11926878)
· [Apple upload requirements](https://developer.apple.com/news/upcoming-requirements/)

Run the same regression suite locally after importing the project.

```sh
python3 tools/verify_project.py
godot --headless --editor --import --path .
godot --headless --path . --script tests/mission_rules_test.gd
```

### Configure store signing

In **GitHub → Settings → Environments**, create `testflight` and `google-play`.
Add the matching variables and secrets to each environment. In each environment,
allow your default branch for manual releases and add a **Tag** rule for
`mobile-v*` to enable tag-triggered releases. The app IDs must match the app
records in the stores.

| Environment | GitHub variables |
|---|---|
| `testflight` | `IOS_BUNDLE_ID`, `APPLE_TEAM_ID` |
| `google-play` | `ANDROID_APPLICATION_ID` |

| Environment | GitHub secret | Value |
|---|---|---|
| `testflight` | `APPLE_CERTIFICATE_P12_B64` | Base64 of the Apple Distribution certificate and private key exported as a `.p12` |
| `testflight` | `APPLE_CERTIFICATE_PASSWORD` | Password used to export the `.p12` |
| `testflight` | `APPLE_PROVISIONING_PROFILE_B64` | Base64 of the App Store distribution `.mobileprovision` for the bundle ID |
| `testflight` | `APP_STORE_CONNECT_KEY_ID` | App Store Connect team API key ID |
| `testflight` | `APP_STORE_CONNECT_ISSUER_ID` | App Store Connect issuer ID |
| `testflight` | `APP_STORE_CONNECT_KEY_P8_B64` | Base64 of the App Store Connect team API key's `.p8` file |
| `google-play` | ANDROID_KEYSTORE_B64 | Base64 of the Android **upload** keystore registered for Play App Signing |
| `google-play` | `ANDROID_KEY_ALIAS` | Alias of the signing key |
| `google-play` | `ANDROID_KEYSTORE_PASSWORD` | Keystore and key password, which must match for the Godot exporter |
| `google-play` | `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` | Raw JSON for a service account with Google Play Developer API access and release permission on the app's testing tracks |

Create the app records in App Store Connect and Play Console. Use an Apple
Distribution certificate with the matching private key and a profile for the
same app ID. In Google Play, invite the service account in **Users and
permissions** and grant it access to this app. For a new Play app, upload its
first signed AAB manually in Play Console before using the API. Use the
build-only option below to create that AAB.
[Apple manual signing](https://help.apple.com/xcode/mac/current/en.lproj/dev1bf96f17e.html)
· [TestFlight upload](https://docs.fastlane.tools/actions/upload_to_testflight/)
· [Google Play service account setup](https://docs.fastlane.tools/actions/upload_to_play_store/)

On Windows, copy each base64 file value directly to the clipboard with
PowerShell, replacing the path for each secret.

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\path\to\file")) | Set-Clipboard
```

To configure online missions in store builds, add repository variables
`SUPABASE_PROJECT_URL` and `SUPABASE_PUBLISHABLE_KEY` together. These public
client values are packaged in `supabase.cfg`.

### Publish automatically from a release tag

Once store signing and first-upload setup are complete, tag a commit on the
default branch with the app version and an unused build number.

```sh
git tag mobile-v0.1.0-build.2
git push origin mobile-v0.1.0-build.2
```

The tag starts **Mobile release**, which runs the game tests, signs the selected
platform builds, and uploads to TestFlight and Google Play Internal testing.
Tag releases use an AAB for Google Play. To publish only one platform from
tags, set the repository variable `MOBILE_RELEASE_PLATFORM` to `android` or
`ios`. It defaults to `both`.

### Build and upload a release manually

1. In GitHub, open **Actions → Mobile release → Run workflow** and select the
   default branch.
2. Choose **ios**, **android**, or **both**, set the app version, and use a
   build number higher than the last one uploaded to either selected store.
3. Leave **upload** checked to send the IPA to TestFlight and the Android
   package to Google Play's **Internal testing** track. Uncheck it for signed
   artifacts only, such as the first Play Console upload.
4. Use **aab** for new Google Play apps. Choose **apk** only for an existing
   app whose Play Console accepts APK uploads. The Android job always retains
   both signed files as artifacts. [Android App Bundle requirement](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html)

TestFlight processes the uploaded build before it becomes available. Assign it
to the intended tester groups in App Store Connect. To retry after a partial
upload, select only the platform that failed and use a fresh build number if
that store already accepted the previous upload.

## Future integration

Hook the `CREATE MISSION PROFILE` callback inside `scripts/main_menu.gd` to your actual prelaunch/gameplay scene. Settings and saved mission configurations are already implemented and can be reused by later scenes.

**Font attribution:** Sixtyfour by Jens Kutílek, provided by the Google Fonts project under the SIL Open Font License 1.1. https://github.com/google/fonts/tree/main/ofl/sixtyfour


## Portrait + landscape main menu (Godot 4.7)

`MainMenu` now detects `viewport_height > viewport_width` automatically.
Its menu `GridContainer` switches to **1 column in portrait** (four stacked
full-width buttons) and **4 columns in landscape** (one row). The spaceship
keeps a 4:3 aspect ratio and grows/shrinks within the remaining space.

## Testing mobile layouts on desktop

Enter the dimensions as **width × height**. For Apple devices, use the logical
dimensions in points. The iPhone 16 Pro uses **402 × 874** points in portrait
and **874 × 402** in landscape. Its **1206 × 2622** native panel resolution
has three physical pixels per point on each axis.

1. Stop the game and open **Project → Project Settings → Display → Window**.
2. Under **Size**, set **Viewport Width** and **Viewport Height** to the
   device preset. Set **Window Width Override** and **Window Height Override**
   to the same pair for the desktop window. Enable **Advanced Settings** if
   the override fields are hidden.
3. Keep **Stretch Mode** set to `canvas_items` and **Stretch Aspect** set to
   `expand`. If a tablet window is too large for your monitor, reduce only the
   window override dimensions by the same percentage on both axes. For example,
   a **1024 × 1366** viewport can use a **768 × 1024** window.
4. Press **F5**. If the editor resizes the embedded game preview, run the game
   in a separate window to check the chosen size.

The viewport dimensions matter for layout tests. Last Hegemon uses viewport
size for its responsive layouts, so changing only the window overrides while
using a **1280 × 720** viewport can miss compact layouts.
[Godot resolution and stretch settings](https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html)

| Device or preview | Portrait | Landscape |
|---|---:|---:|
| iPhone 16e or 17e | 390 × 844 | 844 × 390 |
| iPhone 15 or 16 | 393 × 852 | 852 × 393 |
| iPhone 16 Pro, 17 Pro, or 18 Pro | 402 × 874 | 874 × 402 |
| iPhone Air | 420 × 912 | 912 × 420 |
| iPhone 16 Plus | 430 × 932 | 932 × 430 |
| iPhone 16 Pro Max, 17 Pro Max, or 18 Pro Max | 440 × 956 | 956 × 440 |
| iPhone Duo outer display, scaled preview | 466 × 678 | 678 × 466 |
| iPhone Duo inner display, scaled preview | 626 × 890 | 890 × 626 |
| iPad mini (A17 Pro or 6th gen) | 744 × 1133 | 1133 × 744 |
| iPad mini (A20 Pro) | 756 × 1158 | 1158 × 756 |
| iPad (A16) or iPad Air 11-inch | 820 × 1180 | 1180 × 820 |
| iPad Pro 11-inch (M4 or M5) | 834 × 1210 | 1210 × 834 |
| iPad Air 13-inch | 1024 × 1366 | 1366 × 1024 |
| iPad Pro 13-inch (M4 or M5) | 1032 × 1376 | 1376 × 1032 |
| Galaxy S26, scaled preview | 360 × 780 | 780 × 360 |
| Galaxy Tab S11, scaled preview | 640 × 1024 | 1024 × 640 |

See the [full device table](MOBILE_DISPLAY_SIZES.md) for additional models.
The Duo and Galaxy presets approximate the shape of each display. Check
safe-area insets, touch input, and tablet window resizing on a device or emulator.

### Taking a screenshot on Windows

Press **Windows + Shift + S**. In Snipping Tool, choose **Rectangle** and drag
around the game, or choose **Window** and click the game window. Press
**Ctrl + V** to paste the capture into a chat, or open the Snipping Tool
notification and press **Ctrl + S** to save it.
[Microsoft Snipping Tool guide](https://support.microsoft.com/en-us/windows/apps/use-snipping-tool-to-capture-screenshots.)

## Settings scene & shared starfield (latest)

See [`SETTINGS_AND_STARFIELD_UPDATE.md`](SETTINGS_AND_STARFIELD_UPDATE.md) for screenshots, settings persistence, difficulty badges, 0–100 audio sliders, and shared shooting-star shader.
