# Responsive studio intro (Godot 4.7)

This update changes `scripts/boot.gd` and adds 12 tall-frame exports at `assets/logo/portrait_frames/`.

- **Portrait:** Plays 720x1560 full-bleed, storm-extended frames with the logo lettering preserved. Uses `TextureRect.STRETCH_KEEP_ASPECT_COVERED` so the screen is filled without distorting the logo.
- **Landscape:** Keeps the original 358x358 frames, centered and scaled to the available height.
- **Transitions:** Both orientations retain the original 12 x 180 ms frame timing, lightning SFX on frame 6, and 2 second hold on the last frame.
- **Rotation:** The active frame switches to the other image set automatically if the aspect ratio flips.
- **Skip:** The skip button remains within the viewport.

Install the patch by unzipping into `~/Projects/LastHegemon` (the patch contains paths relative to that directory), or unzip the complete project at `~/Projects`.

Set Window Width/Height Overrides to 390x844 for a portrait test, 844x390 for a landscape test. This affects the viewport window size only; the responsive logic is the same.
