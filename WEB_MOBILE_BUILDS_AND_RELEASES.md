## GitHub Actions mobile builds and releases

**Game CI and releases** runs on pushes and pull requests. It checks assets,
imports the Godot project, and runs headless gameplay tests once before the
platform jobs. Pull requests and pushes to other branches publish a debug APK
and an unsigned iOS archive. Pushes to `main` produce signed mobile artifacts.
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
allow deployments from `main` and ensure any environment protection rules
allow the uploads to run unattended. The app IDs must match the app records in
the stores.

| Environment | GitHub variables |
|---|---|
| `testflight` | `IOS_BUNDLE_ID`, optional `APPLE_TEAM_ID` |
| `google-play` | `ANDROID_APPLICATION_ID` |

The iOS build reads the Apple Team ID from the provisioning profile. If you set
`APPLE_TEAM_ID` in GitHub, its value must match the profile's Team ID.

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

### Upload signed builds automatically

On a push to `main`, after gameplay tests pass, the workflow builds the signed
Android and iOS packages and the web bundle in parallel. Once all three builds
succeed, it uploads the IPA to TestFlight and the AAB to Google Play as an
**Internal testing** draft and deploys the web bundle to Cloudflare Workers.

| Optional GitHub repository variable | Default | Purpose |
|---|---|---|
| `MOBILE_APP_VERSION` | `0.1.0` | Store version in `X.Y.Z` format. Set it to the version you plan to release. |
| `MOBILE_BUILD_OFFSET` | `1000` | Added to the workflow run number for both platforms. Raise it if needed so the next automatic build number exceeds the highest one already uploaded to either store. |

When Apple finishes processing the build, open **App Store Connect → TestFlight**
to manage beta distribution, or select the build for the App Store version you
want to submit. In **Play Console → Internal testing**, review the draft or
select the uploaded bundle for another track. Submit and roll out releases in
the respective consoles.

### Build or upload on demand

1. In GitHub, open **Actions → Game CI and releases → Run workflow** and select `main`.
2. Choose **ios**, **android**, or **both**. Leave the app version and build
   number blank to use the automatic values, or enter a version and an unused
   build number higher than the last one uploaded to either selected store.
3. Leave **upload** checked to send the IPA to TestFlight and the Android
   package to Google Play as an **Internal testing** draft. Uncheck it for signed
   artifacts only, such as the first Play Console upload.
4. Use **aab** for new Google Play apps. Choose **apk** only for an existing
   app whose Play Console accepts APK uploads. The Android job always retains
   both signed files as artifacts. [Android App Bundle requirement](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html)

If an upload job fails, rerun failed jobs to retry the upload using the signed
artifact and original build number. If the store already accepted that number,
start a new run for that platform with a fresh number. Keep the next automatic
build above any numbers reserved by manual uploads.

## Browser build and Cloudflare Workers

The [Game CI and releases workflow](.github/workflows/mobile-release.yml) exports Last Hegemon with Godot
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

A push to `main` or a manual run from `main` with **both** selected and **upload**
enabled deploys the combined bundle after the mobile and web builds succeed.
The Worker keeps its existing domain configuration. After the first deploy,
open `https://mossytreestudio.dev/` and use **Play in browser** to check `/play/`.
See [Cloudflare's Worker deployment permissions](https://developers.cloudflare.com/workers/authorization/workers/).

From the extracted `studio-worker` directory, run
`npx wrangler@4.165.0 dev --config wrangler.json --name last-hegemon-preview`
to preview the artifact locally. When a Godot file exceeds the 25 MiB asset
limit, the bundle includes a Worker script that streams the file from smaller
static assets so the game can load it at its original URL.
