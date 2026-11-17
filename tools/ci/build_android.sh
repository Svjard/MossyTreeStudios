#!/usr/bin/env bash
set -euo pipefail

export CI_PLATFORM=android
python3 tools/ci/configure_export.py
sdk="${ANDROID_HOME:?Android SDK path is missing}"
sdkmanager="$sdk/cmdline-tools/latest/bin/sdkmanager"
"$sdkmanager" --sdk_root="$sdk" "platform-tools" "build-tools;36.1.0" "platforms;android-36" "ndk;29.0.14206865"

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/godot"
mkdir -p "$config_dir" "$RUNNER_TEMP/mobile"
cat > "$config_dir/editor_settings-4.7.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$sdk"
export/android/java_sdk_path = "$JAVA_HOME"
EOF

godot --headless --editor --import --path .
if [[ "${CI_SIGNED:-false}" == true ]]; then
  : "${ANDROID_KEYSTORE_B64:?Missing Android upload keystore}"
  : "${GODOT_ANDROID_KEYSTORE_RELEASE_USER:?Missing Android key alias}"
  : "${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:?Missing Android keystore password}"
  export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$RUNNER_TEMP/android-upload.keystore"
  umask 077
  printf '%s' "$ANDROID_KEYSTORE_B64" | base64 --decode > "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH"
  trap 'rm -f "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH"' EXIT
  godot --headless --path . --install-android-build-template --export-release "Android AAB" "$RUNNER_TEMP/mobile/LastHegemon.aab"
  godot --headless --path . --export-release "Android APK" "$RUNNER_TEMP/mobile/LastHegemon.apk"
  test -s "$RUNNER_TEMP/mobile/LastHegemon.aab"
  verification="$(LC_ALL=C jarsigner -verify "$RUNNER_TEMP/mobile/LastHegemon.aab")"
  grep -q '^jar verified\.$' <<< "$verification"
else
  godot --headless --path . --install-android-build-template --export-debug "Android APK" "$RUNNER_TEMP/mobile/LastHegemon.apk"
fi
test -s "$RUNNER_TEMP/mobile/LastHegemon.apk"
"$sdk/build-tools/36.1.0/apksigner" verify "$RUNNER_TEMP/mobile/LastHegemon.apk"
