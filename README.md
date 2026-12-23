# ADHINAN HORROR GAME (v1.0 — Cinematic Upgrade)

**ADHINAN PRESENTS** — A cinematic survival horror upgrade built directly on top of the original `ADHINAN_HORROR_GAME` v0.1 project, preserving **100% of original functions, controls, world coordinates, item IDs, Ghost AI logic, and `user://save.cfg` format**.

## Opening the Project
1. Extract `ADHINAN_HORROR_GAME_CINEMATIC.zip`.
2. Open **Godot 4.8** → **Import** → select `ADHINAN_HORROR_GAME/project.godot`.
3. Wait for initial asset import (`.glb` models, `.png` PBR textures, `.wav` audio).
4. Press **F5** to play.

## Controls
- **PC**: `WASD` move, `Mouse` look, `Shift` run, `C` crouch, `Space` jump, `F` torch, `E` pick up, `Esc` pause menu.
- **Mobile**: Left-side drag = move (with visual virtual joystick), Right-side drag = look, Right-side touch buttons = `LIGHT`, `USE`, `RUN`, `CROUCH`.

## Objective
Find **3 diaries** (`diary1` Village House, `diary2` Abandoned Hospital, `diary3` Western Pine Forest) and collect **batteries** (`battery1`, `battery2`) along the way, then escape through the **Red Gate** at the north end of the road `(0, 0, -74)`. Progress auto-saves to `user://save.cfg` on every pickup.

## What Was Upgraded (Without Changing Any Core Function)
- **9 Real Binary glTF 2.0 (`.glb`) 3D Models**: Revenant ghost, pine tree, diary book, lantern battery, hospital bed, street lamp, red gate archway, abandoned car wreck, mossy rock cluster.
- **Seamless PBR Texture Sets (`.png`)**: Albedo, normal, roughness, and AO maps for wet cracked asphalt, mossy forest ground, weathered village plaster/brick walls, abandoned hospital tile walls & checkerboard floors, terracotta roof tiles, wood planks, tree bark, rusted metal, ghost cloth, and foliage.
- **26 Cinematic Audio Files (44.1 kHz `.wav`)**: Ambient horror drone, haunting menu theme, rain loop, 3 rolling thunder variations, realistic lub-dub heartbeat, 12 surface-aware footsteps (asphalt, grass, wood, tile), torch clicks, diary/battery pickups, horror chase sting, damage impact, escape chord, and UI click.
- **3 Custom Godot 4 Shaders (`.gdshader`)**: Fullscreen cinematic post-processing (film grain, vignette, chromatic aberration, danger/damage crimson pulse), ethereal swaying ghost shroud, and wind-swaying foliage.
- **Cinematic Real-Game Presentation**: Live sweeping camera intro over the rain-slicked village street, ACES Filmic tonemapping, ProceduralSkyMaterial day/night cycle, flickering street/porch lights, pulsing Red Gate beacon, head-bob, FOV kick, strafe roll, torch inertia & low-battery flicker, diary lore popup card, sleek HUD bars, compass, and Pause menu with Graphics High/Low toggle.

## Honest Scope Note
- All models, PBR textures, and audio files were **procedurally generated** locally (zero restricted third-party assets, 100% portable & free to modify).
- Godot 4.8 executable was **not** available in the build sandbox, so runtime import was not executed in-engine here; all `.glb`, `.png`, `.wav`, `.gd`, `.gdshader`, and `res://` paths were statically validated.
