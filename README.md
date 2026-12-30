# Night Desk

A short first-person horror opening, made with Godot 4.8.

Answer the phone, rub out the wall, get the stair key from records, and get back out. The key also opens the service passage behind reception. She watches from her room before then.

- WASD move, Shift run (limited stamina), mouse look
- E use, open doors, read notes; F flashlight, R restart, Esc frees the mouse
- Q opens the pencil plan. Click a line to draw or erase it. You can't move while reading it.

Open `project.godot` in Godot and press F5. Test: `godot --headless --import`, then `godot --headless -s tests/run.gd`.

The picture is 360 lines of 3D with nearest upscaling, under a VHS filter (`post_fx.gd`, `post.gdshader`). HUD text stays sharp. Surfaces use `psx.gdshader` for vertex snapping and affine textures; `snap_lines` and `affine` set how strong.

Levels are text files in `levels/`; see `AGENTS.md`. Models are CC0 PSX assets by hoakit (`models/SOURCES.md`). `tools/bake.gd` writes an editable scene of a level. Sounds come from the earlier `stushevatsya` project.
