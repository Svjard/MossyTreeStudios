# Last Hegemon

A **Godot 4.7** card game where you command a carrier and defeat the enemy armada before it destroys your crew.
You can play alone or work with other players. Use cards to attack enemy ships, activate your systems, and
survive their return fire. Defeat all twelve ships — Vanguards, Commanders, then Hegemons — to win.

## Code & Assets

### Project Structure

| Folder | Purpose |
| --- | --- |
| `.github/actions/` | Reusable GitHub Actions used by the project. |
| `.github/actions/setup-godot/` | Sets up the Godot version and export templates for CI builds. |
| `.github/workflows/` | Continuous integration, build, and deployment workflows. |
| `assets/audio/` | Sound effects and other game audio. |
| `assets/cards/` | Card artwork and related card visuals. |
| `assets/fonts/` | Fonts used by the game. |
| `assets/logo/` | Mossy Tree Studio logo artwork and intro animation source assets. |
| `assets/logo/frames/` | Frames for the standard intro logo animation. |
| `assets/logo/portrait_frames/` | Frames for the portrait intro logo animation. |
| `assets/ships/` | Player and enemy ship artwork. |
| `assets/ui/` | User interface artwork and visual elements. |
| `assets/ui/difficulty/` | Difficulty icons and badges. |
| `export_templates/` | Godot export template files, when locally provided. |
| `feature_profiles/` | Godot editor feature profiles for focused editing layouts. |
| `marketing/google-play/` | Graphics and materials prepared for Google Play listings. |
| `marketing/store-icons/` | App icons and other store listing icons. |
| `scenes/` | Godot scenes for menus, gameplay, and other screens. |
| `script_templates/` | Custom script templates available in the Godot editor. |
| `scripts/` | GDScript code for game rules, state, UI, and interactions. |
| `shaders/` | Godot shaders for backgrounds, lighting, and visual effects. |
| `supabase/` | SQL setup scripts for online matchmaking and mission data. |
| `tests/` | Automated gameplay and rules regression tests. |
| `text_editor_themes/` | Custom Godot script editor color themes. |
| `tools/` | Developer utilities for installing, configuring, and verifying the project. |
| `tools/ci/` | Scripts used by CI to build mobile targets and package the web release. |
| `website/` | Mossy Tree Studio website source. The web workflow packages it with the Godot export at `/play/`. |
| `website/assets/` | Images and static resources used by the studio website. |

## Online Matchmaking via Supabase

See [SUPABASE_MATCHMAKING.md](SUPABASE_MATCHMAKING.md) for setup, architecture,
multiplayer scope, and two-device testing instructions.

## Web & Mobile Builds / Releases

See [WEB_MOBILE_BUILDS_AND_RELEASES.md](WEB_MOBILE_BUILDS_AND_RELEASES.md) for mobile CI, web deployment, store signing, and release instructions.

**Font attribution:** Sixtyfour by Jens Kutílek, provided by the Google Fonts project under the SIL Open Font License 1.1. https://github.com/google/fonts/tree/main/ofl/sixtyfour

## Testing

See [MOBILE_DISPLAY_SIZES.md](MOBILE_DISPLAY_SIZES.md) for screen sizes to test against as well as orientations.
