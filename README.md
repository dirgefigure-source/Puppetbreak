# Puppetbreak（偶魂破晓）

A 2D side-scrolling pixel action roguelite built in **Godot 4.7**, featuring procedural 3D cel-shaded pixel puppet knights, pre-baked PixelFX sprite atlases, dual-weapon switching, parry/pogo/rally combat, interactive traps, Boss battles, and 3-choice roguelite blessings.

## Features

- **Procedural PixelFX Engine (`pixelfx/`)**: Pure GDScript port of `patch-gg/pixelfx` software rasterizer, 3D skeleton IK rig (`PFRig`), 11 procedural weapons, and 13 procedural VFX.
- **60+ FPS Baked Atlas Pipeline (`game/fx/pixel_baker.gd`)**: Pre-bakes character animations (`SpriteFrames`) and 16 VFX sprite atlases (`assets/baked/`) for instant startup and smooth GPU rendering.
- **High-Agency Combat (`game/player/player.gd`)**:
  - **Dual Weapons (`C` / `Tab`)**: Switch between agile Sword combos and heavy Hammer ground smashes with Switch Burst attacks.
  - **Parry (`F`)**: Deflect melee strikes for a `1.5x` stun window or reflect enemy projectiles back at `2.5x` damage.
  - **Aerial Pogo (`S + J`)**: Downward air slash bounces off enemies/dummies/barrels and resets Dash cooldown.
  - **Rally Mechanic**: Recover recently lost HP through aggressive melee strikes.
  - **Frost Shatter (`Q` + Hammer)**: Freeze enemies with Frost Nova and smash them with the Hammer for `2.0x SHATTER!` critical damage.
- **Enemies, Hazards & Boss (`game/enemies/`, `game/world/`)**:
  - Raiders, Armored Brutes, Bow Archers, Self-Destructing Bombers, Elite Affixes (`【疾风】`, `【雷鸣】`, `【铁壁】`), Explosive Barrels, Spike Traps, and the Wave-3 Boss (**暗影重锤领主**).
- **Roguelite Blessings (`game/world/arena_level.gd`)**: Pick 1 of 3 build-defining blessings after clearing each wave (`1` / `2` / `3` or click).

## Controls

| Action | Keys |
| --- | --- |
| Move | `A` / `D` or `←` / `→` |
| Jump | `Space` / `W` / `↑` |
| Attack | `J` / `Z` / `Left Click` |
| Aerial Pogo | `S + J` (mid-air) |
| Switch Weapon (Sword ⇄ Hammer) | `C` / `Tab` |
| Parry | `F` |
| Dash | `Shift` / `K` / `L` |
| Frost Nova | `Q` / `U` / `Right Click` |
| Choose Blessing | `1` / `2` / `3` or Click |
| Reset Run | `R` |

## Scenes

- Main Game: `res://scenes/game.tscn`
- PixelFX Effect Gallery: `res://scenes/gallery.tscn`
- Offline FX Atlas Baker: `godot --headless --path . --script res://tools/bake_fx_assets.gd`
