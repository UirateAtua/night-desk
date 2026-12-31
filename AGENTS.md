# Level rules

- Levels are text in `levels/`. One cell is 2 m. Symbols are listed in `level.gd`.
- Colors, fog and light values come only from `levels/presets.json`. Pick a preset; never invent values.
- Every room has a preset, a sound and 1 to 3 lights. Every floor cell is in a room or is a pencil wall.
- Props come only from the kit (`Level.PROPS`). Add to the kit before using something new.
- Every room needs at least one prop, standing against a wall.
- The Rescue lives in `rescue/`; its cave and blizzard presets are in `levels/presets.json`. A level with no story yet is checked with `Lint.layout_errors`. The route is `"organic"`: edit `tools/make_route.py` (not `route.json`); `rescue/rock.gd` builds the cave from uploaded assets round the walkable cells, and a dressing entry with `"wall"` is placed against it. Keep one-cell walls out of the big caverns. The office levels use the first 24 palette colours.
- Textures use only `levels/palette.json` and are at most 128 px. Make them with `tools/make_textures.gd`.
- `locked` lists doorways that open only once a flag is set; she cannot pass them before.
- The level must be finishable: phone, then key, then exit, counting pencil lines.
- Models come only from `models/` (CC0, see `SOURCES.md`); register them in `kit.gd`.
- `events` in the level file drive the story. The lint follows them to a `win`.
- `screens` and `sharpeners` hang on a wall; screens block sight, not walking.
- Pencil walls fill one cell, so passages with one are one cell wide.
- `wrongness` lists what changes at each story step (a new `set` flag): lamps per room (`on`, `off`, `flicker`, `dead`), doors left `ajar`, the note's text, least tape damage and hum pitch.
- Files in `assets/` are originals and Godot ignores them. The game's copies come from `tools/prepare_assets.mjs` and `tools/prepare_sounds.sh`; credit them in `CREDITS.md`.
- The Rescue's tests are separate: `godot --headless -s tests/rescue.gd`. Its radio lines are in `rescue/lines.json`.
- After any change run the tests, then `tools/photo.gd` and look at the pictures.
