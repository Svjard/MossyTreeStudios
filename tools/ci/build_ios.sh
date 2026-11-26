#!/usr/bin/env bash
set -euo pipefail

export CI_PLATFORM=ios
work="$RUNNER_TEMP/ios"
output="$RUNNER_TEMP/mobile"
archive="$work/LastHegemon.xcarchive"
mkdir -p "$work/project" "$output"

if [[ "${CI_SIGNED:-false}" == true ]]; then
  : "${APPLE_CERTIFICATE_P12_B64:?Missing Apple Distribution certificate}"
  : "${APPLE_CERTIFICATE_PASSWORD:?Missing Apple certificate password}"
  : "${APPLE_PROVISIONING_PROFILE_B64:?Missing App Store provisioning profile}"
  umask 077
  keychain="$work/signing.keychain-db"
  profile_path=""
  cleanup() {
    if [[ -f "$keychain" ]]; then security delete-keychain "$keychain" >/dev/null 2>&1 || true; fi
    if [[ -n "$profile_path" ]]; then rm -f "$profile_path"; fi
    rm -f "$work/signing.p12" "$work/signing-compatible.p12" "$work/signing-encrypted.pem" \
      "$work/app.mobileprovision" "$work/profile.plist"
  }
  trap cleanup EXIT
  printf '%s' "$APPLE_PROVISIONING_PROFILE_B64" | base64 -D > "$work/app.mobileprovision"
  security cms -D -i "$work/app.mobileprovision" > "$work/profile.plist"
  profile_team="$(/usr/libexec/PlistBuddy -c 'Print :TeamIdentifier:0' "$work/profile.plist")"
  profile_uuid="$(/usr/libexec/PlistBuddy -c 'Print :UUID' "$work/profile.plist")"
  profile_app="$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:application-identifier' "$work/profile.plist")"
  configured_team="${APPLE_TEAM_ID:-}"
  configured_team="${configured_team#"${configured_team%%[![:space:]]*}"}"
  configured_team="${configured_team%"${configured_team##*[![:space:]]}"}"
  if [[ ! "$profile_team" =~ ^[A-Z0-9]{10}$ ]]; then
    echo "The provisioning profile must contain a valid Apple Team ID." >&2
    exit 1
  fi
  if [[ -n "$configured_team" && "$configured_team" != "$profile_team" ]]; then
    echo "APPLE_TEAM_ID in GitHub must match the Team ID in the provisioning profile." >&2
    exit 1
  fi
  export APPLE_TEAM_ID="$profile_team"
fi

python3 tools/ci/configure_export.py
if [[ "${CI_SIGNED:-false}" == true ]]; then
  if [[ "$profile_app" != *".$IOS_BUNDLE_ID" ]]; then
    echo "The provisioning profile does not match IOS_BUNDLE_ID." >&2
    exit 1
  fi
  openssl_bin="$(brew --prefix openssl@3)/bin/openssl"
  if ! printf '%s' "$APPLE_CERTIFICATE_P12_B64" | base64 -D > "$work/signing.p12"; then
    echo "::error::APPLE_CERTIFICATE_P12_B64 is not valid Base64. Copy it again from the .p12 file."
    exit 1
  fi
  if ! "$openssl_bin" pkcs12 -legacy -in "$work/signing.p12" -passin env:APPLE_CERTIFICATE_PASSWORD -noout; then
    echo "::error::OpenSSL could not verify the .p12. Check that APPLE_CERTIFICATE_P12_B64 contains the complete PKCS#12 file and APPLE_CERTIFICATE_PASSWORD is its export password."
    exit 1
  fi

  keychain_password="$("$openssl_bin" rand -hex 24)"
  security create-keychain -p "$keychain_password" "$keychain"
  security set-keychain-settings -lut 21600 "$keychain"
  security unlock-keychain -p "$keychain_password" "$keychain"
  if ! security import "$work/signing.p12" -k "$keychain" -P "$APPLE_CERTIFICATE_PASSWORD" -T /usr/bin/codesign; then
    echo "OpenSSL verified the .p12 password. Retrying Keychain import with a compatible PKCS#12 encoding."
    # Keep the intermediate private key encrypted with the temporary keychain password.
    if ! SIGNING_REPACK_PASSWORD="$keychain_password" "$openssl_bin" pkcs12 -legacy \
      -in "$work/signing.p12" -passin env:APPLE_CERTIFICATE_PASSWORD \
      -passout env:SIGNING_REPACK_PASSWORD -out "$work/signing-encrypted.pem" ||
      ! SIGNING_REPACK_PASSWORD="$keychain_password" "$openssl_bin" pkcs12 -export \
        -in "$work/signing-encrypted.pem" -passin env:SIGNING_REPACK_PASSWORD -passout env:SIGNING_REPACK_PASSWORD \
        -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES -macalg sha1 -out "$work/signing-compatible.p12"; then
      echo "::error::Could not repackage the verified .p12. Check that it contains the Apple Distribution certificate and its private key."
      exit 1
    fi
    if ! security import "$work/signing-compatible.p12" -k "$keychain" -P "$keychain_password" -T /usr/bin/codesign; then
      echo "::error::Keychain rejected the Apple Distribution identity after the .p12 password was verified and the file was repackaged."
      exit 1
    fi
  fi
  security set-key-partition-list -S apple-tool:,apple: -s -k "$keychain_password" "$keychain" >/dev/null
  security list-keychains -d user -s "$keychain" "$HOME/Library/Keychains/login.keychain-db"
fi

xcodebuild -version
xcodebuild -showsdks
godot --headless --editor --import --path .
godot --headless --path . --export-release "iOS" "$work/project/LastHegemon.ipa"
project="$work/project/LastHegemon.xcodeproj"
test -f "$project/project.pbxproj"
build_args=(-project "$project" -scheme LastHegemon -configuration Release -destination 'generic/platform=iOS' -archivePath "$archive")

if [[ "${CI_SIGNED:-false}" != true ]]; then
  xcodebuild "${build_args[@]}" CODE_SIGNING_ALLOWED=NO archive
  test -d "$archive/Products/Applications/LastHegemon.app"
  ditto -c -k --keepParent "$archive" "$output/LastHegemon-unsigned.xcarchive.zip"
  exit
fi

profile_dir="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
mkdir -p "$profile_dir"
profile_path="$profile_dir/$profile_uuid.mobileprovision"
cp "$work/app.mobileprovision" "$profile_path"

xcodebuild "${build_args[@]}" CODE_SIGN_STYLE=Manual "DEVELOPMENT_TEAM=$APPLE_TEAM_ID" \
  "CODE_SIGN_IDENTITY=Apple Distribution" "PROVISIONING_PROFILE_SPECIFIER=$profile_uuid" archive

/usr/bin/python3 - "$work/ExportOptions.plist" "$profile_uuid" <<'PY'
import os
import plistlib
import sys

with open(sys.argv[1], "wb") as output:
    plistlib.dump({
        "method": "app-store-connect",
        "destination": "export",
        "signingStyle": "manual",
        "signingCertificate": "Apple Distribution",
        "teamID": os.environ["APPLE_TEAM_ID"],
        "provisioningProfiles": {os.environ["IOS_BUNDLE_ID"]: sys.argv[2]},
        "manageAppVersionAndBuildNumber": False,
    }, output)
PY
xcodebuild -exportArchive -archivePath "$archive" -exportOptionsPlist "$work/ExportOptions.plist" -exportPath "$output"
test -s "$output/LastHegemon.ipa"
