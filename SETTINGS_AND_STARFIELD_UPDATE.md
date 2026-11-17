# Last Hegemon — Settings Scene and Starfield Update (Godot 4.7)

## What changed

- `scenes/Settings.tscn` is a standalone settings scene, reached from Main Menu's `SETTINGS` button.
- Both scenes instantiate the SAME reusable `scenes/Starfield.tscn` / `scripts/starfield.gd` backed by `shaders/starfield.gdshader`.
- The starfield now mixes faint and bright stars, color-temperature variation, twinkling, soft glows, parallax-style drift, and occasional short shooting-star streaks. Shooting stars are deterministic and GPU-based, without particle nodes or bitmap textures.
- Settings has the Last Hegemon title **without** the Awaiting Crew Command plaque, the floating ship, 0–100 Sound Effects and Music sliders, a swipe/tap difficulty carousel (Cadet, Veteran, Admiral), and a bottom SAVE SETTINGS button.
- Settings automatically arranges controls in portrait or landscape and keeps options scrollable on short screens.
- Preferences are persisted by `GameState` to Godot's `user://last_hegemon_settings.json`; the soundtrack/SFX buses have independent volume controls. The lightning intro uses the SFX bus.
- The default difficulty in New Game now follows the difficulty chosen in Settings.
- The three emblem PNGs in `assets/ui/difficulty/` are newly created placeholders because the existing project ZIP had no difficulty-icon files. SVG source is included so they can be replaced later.

## Update your existing project on macOS

Using the patch is recommended because **it doesn't overwrite `project.godot`**, preserving your 390×844 portrait window configuration.

```sh
unzip -o ~/Downloads/LastHegemon_Settings_Starfield_Patch.zip -d ~/Projects/LastHegemon
```

Reopen the project in Godot 4.7. Open `MainMenu.tscn` and choose SETTINGS, or run from `Boot.tscn`.

## Mobile orientation

For automatic iPhone/iPad portrait and landscape rotation choose:

**Project → Project Settings → Display → Window → Handheld → Orientation → Sensor**.

The complete downloadable project uses Sensor. The patch intentionally leaves that setting untouched in your existing project.

## Controls

- Tap on the left or right side of the difficulty selector, swipe horizontally, or use arrow keys when it has keyboard focus.
- Drag the two sliders. The percentages update immediately, but preferences are **only saved after SAVE SETTINGS** is pressed.
- The SAVE button persists changes and returns to the main menu.
- Escape/back abandons pending changes and returns to the main menu.

## Sound buses

`GameState` ensures two buses exist at runtime:

- `SFX`: lightning and other future game sound effects.
- `Music`: for any music streams added later (there is currently no background music file in the project).

Set the `bus` property of each new `AudioStreamPlayer` to `SFX` or `Music`. Both sliders use linear 0..100% volume and correctly mute at 0.

## Reuse the starfield elsewhere

```gdscript
const STARFIELD_SCENE = preload("res://scenes/Starfield.tscn")

func _ready() -> void:
    var stars = STARFIELD_SCENE.instantiate()
    add_child(stars) # Add before the foreground UI.
```

Call `stars.apply_preferences()` if you change `GameState.reduce_motion` at runtime while the scene is visible.

## Notes

The settings layout uses native Godot controls and procedural vector UI, so there are no dependencies on plugins or external network services. The included project was structurally validated, but Godot 4.7 itself was not available in this execution environment to run an on-screen engine test.
