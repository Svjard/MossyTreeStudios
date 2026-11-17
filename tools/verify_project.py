#!/usr/bin/env python3
"""Lightweight project-asset reference test; requires Python 3 only."""
from pathlib import Path
import re
root = Path(__file__).resolve().parents[1]
assert (root / 'project.godot').exists()
files = list(root.rglob('*'))
missing=[]
for file in files:
    if not file.is_file() or file.suffix not in {'.gd','.tscn','.godot'}:
        continue
    content=file.read_text(encoding='utf8')
    for reference in re.findall(r'res://[A-Za-z0-9_./-]+', content):
        if reference.endswith(('logo_', 'portrait_')) or '%02d' in reference:
            continue
        if reference.endswith('Sixtyfour.ttf'):  # downloaded optionally
            continue
        if not (root / reference.removeprefix('res://')).exists():
            missing.append((str(file.relative_to(root)), reference))
assert not missing, f'Missing assets: {missing}'
frames=list((root/'assets/logo/frames').glob('logo_*.png'))
assert len(frames)==12, f'Expected 12 PNG frames, got {len(frames)}'
portrait_frames=list((root/'assets/logo/portrait_frames').glob('portrait_*.png'))
assert len(portrait_frames)==12, f'Expected 12 portrait PNG frames, got {len(portrait_frames)}'
for frame in frames + portrait_frames:
    assert frame.read_bytes()[:8] == b'\x89PNG\r\n\x1a\n', frame
for ship in ['ship_dark.png','ship_white.png']:
    assert (root / 'assets/ships'/ship).exists()
print('OK: scenes, scripts, shaders, artwork, audio and all 12 logo frames are present.')
