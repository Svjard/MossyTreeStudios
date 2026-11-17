#!/usr/bin/env python3
"""Apply build-specific values to Godot's tracked export presets."""
import os
import re
from pathlib import Path


def checked(name, pattern, fallback=None):
    value = os.environ.get(name) or fallback
    if value is None or re.fullmatch(pattern, value) is None:
        raise SystemExit(f"Set {name} to a valid value in the GitHub release settings.")
    return value


release = os.environ.get("CI_SIGNED") == "true"
platform = os.environ["CI_PLATFORM"]
version = checked("APP_VERSION", r"(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)", "0.1.0" if not release else None)
build = checked("BUILD_NUMBER", r"[1-9][0-9]{0,8}")
identifier_pattern = r"[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z][a-zA-Z0-9_]*)+"

if platform == "android":
    identifier = checked("ANDROID_APPLICATION_ID", identifier_pattern, "com.example.lasthegemon" if not release else None)
    settings = {"package/unique_name": f'"{identifier}"', "version/code": build, "version/name": f'"{version}"'}
elif platform == "ios":
    identifier = checked("IOS_BUNDLE_ID", identifier_pattern.replace("0-9_", "0-9-"), "com.example.lasthegemon" if not release else None)
    team = checked("APPLE_TEAM_ID", r"[A-Z0-9]{10}", "0000000000" if not release else None)
    settings = {
        "application/bundle_identifier": f'"{identifier}"',
        "application/app_store_team_id": f'"{team}"',
        "application/short_version": f'"{version}"',
        "application/version": f'"{build}"',
    }
else:
    raise SystemExit(f"Unsupported platform: {platform}")

if release and identifier == "com.example.lasthegemon":
    raise SystemExit("Set the application ID to the value registered with the store.")

path = Path("export_presets.cfg")
config = path.read_text(encoding="utf-8")
for key, value in settings.items():
    config, count = re.subn(rf"^{re.escape(key)}=.*$", f"{key}={value}", config, flags=re.MULTILINE)
    if count == 0:
        raise SystemExit(f"Missing preset option {key}")
path.write_text(config, encoding="utf-8")

# The client configuration contains only a public Supabase URL and publishable key.
url = os.environ.get("SUPABASE_PROJECT_URL", "")
publishable_key = os.environ.get("SUPABASE_PUBLISHABLE_KEY", "")
if url or publishable_key:
    if not re.fullmatch(r"https://[a-zA-Z0-9.-]+/?", url) or not re.fullmatch(r"sb_publishable_[a-zA-Z0-9_-]+", publishable_key):
        raise SystemExit("Set both Supabase repository variables to a project URL and publishable key.")
    Path("supabase.cfg").write_text(f'[supabase]\nproject_url="{url}"\npublishable_key="{publishable_key}"\n', encoding="utf-8")
