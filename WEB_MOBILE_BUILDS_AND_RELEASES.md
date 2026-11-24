## GitHub Actions mobile builds and releases

**Game CI** runs on pushes and pull requests. It checks assets, imports the
Godot project, and runs headless gameplay tests once before the platform jobs.
The workflow publishes a debug APK and an unsigned iOS archive as artifacts.
Pull requests and pushes to `main` also build the studio site and web game.
These checks use Godot 4.7.2,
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

## Browser build and Cloudflare Workers

The [Game CI workflow](.github/workflows/ci.yml) exports Last Hegemon with Godot
4.7.2 and packages it with the Mossy Tree Studio site in `website/`. Every
pull request and push to `main` produces a `studio-worker` artifact. The
homepage links to the game at `/play/`. GitHub Actions deploys both together
to the existing Worker that serves `mossytreestudio.dev`.

In GitHub, go to **Settings → Secrets and variables → Actions** and add
these repository settings.

| Name | Setting | Value |
| --- | --- | --- |
| `CLOUDFLARE_WORKER_NAME` | Variable | `misty-resonance-4c9c` |
| `CLOUDFLARE_ACCOUNT_ID` | Variable | Account ID for the account that owns the Worker |
| `CLOUDFLARE_API_TOKEN` | Secret | Token scoped to that account with Workers Scripts Edit permission or equivalent Worker editor access |

A successful build from a push to `main` or a manual run from `main`
deploys the combined bundle once the settings are present. For a manual run,
open **Actions → Game CI → Run workflow**.
The Worker keeps its existing domain configuration. After the first deploy,
open `https://mossytreestudio.dev/` and use **Play in browser** to check `/play/`.
See [Cloudflare's Worker deployment permissions](https://developers.cloudflare.com/workers/authorization/workers/).

From the extracted `studio-worker` directory, run
`npx wrangler@4.165.0 dev --config wrangler.json --name last-hegemon-preview`
to preview the artifact locally. When a Godot file exceeds the 25 MiB asset
limit, the bundle includes a Worker script that streams the file from smaller
static assets so the game can load it at its original URL.
