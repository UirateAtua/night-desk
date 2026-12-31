# Credits

## HoaKit free packs (CC0 1.0)

By hoakit (https://hoakit.itch.io), taken from
https://github.com/hoa-git/cc0-game-assets. Licence:
https://creativecommons.org/publicdomain/zero/1.0/

| In this project | Source file in that repo |
|---|---|
| `models/altar.glb`, `dagger.glb` | `assets/psx-props/` |
| `models/` all other props (see `kit.gd`) | `assets/psx-horror-props/` and `assets/psx-props/` |
| `textures/plaster_green.png` | `assets/psx-horror-textures/manor/manor_wallpaper_stripe.png` |
| `textures/lino.png` | `assets/psx-horror-textures/hospital/hospital_floor_decayed.png` |
| `textures/concrete.png` | `assets/psx-horror-textures/basement/basement_concrete.png` |
| `audio/footstep_tile.wav` | `assets/psx-horror-sounds/footsteps/step_tile_01.ogg` |
| `audio/door_clunk.wav` | `assets/psx-horror-sounds/doors/door_wood_open_01.ogg` |
| `audio/phone_ring.wav` | `assets/psx-horror-sounds/tape_radio/phone_ring_01.ogg` |

Changes made: textures redrawn in the game palette (`tools/make_textures.gd`,
originals in `art/textures/`); sounds converted to 22 kHz mono WAV, turned down,
the footstep trimmed and a pause added after the ring.

Made for this project: the office props (`tools/make_props.py`) and the
hallway wall and ceiling textures (`tools/make_textures.gd`).

Other credits are in the README.

- `audio/rescue/`: placeholder voices made for this project with espeak-ng (`tools/make_voices.py`).
