# DATAMINED

A Metroidvania Roguelike FPS Loot-Shooter where the soundtrack **is** the combat system.
You are a sentient computer chip breaking through blockchains to mine crypto — every
weapon is an instrument with its own BPM ratio and musical stem, and every bullet impact,
ricochet, and parry lands as percussion layered over the master track.

**Engine:** Godot 4.5 (native audio, no middleware) · **Platforms:** PC first

The whole project is text — scenes, resources, scripts, bus layout — so it can be
authored, reviewed, and CI-verified like source code.

## Run it

Open the project in Godot 4.5 and press Play: the boot scene starts the demo track
(freewheeling a silent clock until real music is authored) and prints the beat grid
plus a resolved demo weapon to the output panel.

Headless checks (no editor needed):

```sh
godot --headless -s tests/test_rhythm_math.gd   # rhythm math unit tests
gdparse $(git ls-files '*.gd')                   # syntax (pip install gdtoolkit)
```

## Documentation

| Doc | Contents |
|---|---|
| [docs/GDD.md](docs/GDD.md) | Game Design Document — pillars, loops, chronoshift parry, weapons-as-instruments, progression, non-monetized gacha |
| [docs/AUDIO_ARCHITECTURE.md](docs/AUDIO_ARCHITECTURE.md) | Dynamic audio engine — Conductor clock, stem layering via AudioStreamSynchronized, sync-shot split-layer trick, pitched ricochet percussion, Chronoshift |
| [docs/PROJECT_STRUCTURE.md](docs/PROJECT_STRUCTURE.md) | Folder hierarchy and conventions (all core systems under `_core/`) |

## What exists today

- `_core/audio/conductor.gd` — master rhythm clock (audio-clock derived, beat/bar/16th
  signals, parry & sync-shot judgment, dev freewheel mode)
- `_core/audio/rhythm_math.gd` — pure grid/pitch math, unit-tested headlessly
- `_core/audio/weapon_stem_controller.gd` — bar-quantized stem playback + Sync Shot verdicts
- `_core/audio/music_track.gd` · `_core/weapons/{weapon,weapon_part,weapon_runtime_profile}.gd`
  — the data model where every part drives combat stats **and** audio
- `_content/` — demo track, demo weapon (Hashcannon) with two parts wired in
- `default_bus_layout.tres` — Music / WeaponStems / Percussive / FX buses
