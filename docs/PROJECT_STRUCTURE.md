# DATAMINED — Project Structure

**Version:** 0.2 — Godot port
**Created:** 06/07/2026 · **Revised:** 07/07/2026

All core scripts and systems live under a root **`_core`** folder (`res://_core/`).
The underscore keeps it sorted to the top of the FileSystem dock and cleanly separates
*our systems* from content, art, and add-ons. Everything below is plain text —
scenes (`.tscn`), resources (`.tres`), scripts (`.gd`), project config — so the whole
project can be authored, reviewed, and diffed like source code.

```
DATAMINED/
├── project.godot                 ← project config; Conductor autoload lives here
├── default_bus_layout.tres       ← Master ← Music ← WeaponStems/Percussive/FX
├── _core/                        ← ALL first-party code & core systems
│   ├── audio/
│   │   ├── conductor.gd              ← master rhythm clock (autoload; THE clock)
│   │   ├── rhythm_math.gd            ← pure static grid/pitch math (unit-tested)
│   │   ├── music_track.gd            ← MusicTrack resource: stream, BPM, key/scale
│   │   ├── weapon_stem_controller.gd ← quantized stem playback + sync verdicts
│   │   ├── impact_percussion.gd      ← pitched ricochet one-shots        (next)
│   │   ├── chronoshift.gd            ← parry judgment, bus FX, timescale (next)
│   │   └── hashrate.gd               ← combo → stem layer volumes        (next)
│   ├── weapons/
│   │   ├── weapon.gd                 ← Weapon resource: chassis + parts → resolve()
│   │   ├── weapon_part.gd            ← WeaponPart resource: stats + audio profile
│   │   ├── weapon_runtime_profile.gd ← resolved stats/audio the game reads
│   │   ├── weapon_controller.gd      ← input, fire-grid gating, feedback (next)
│   │   └── projectile_system.gd      ← pooled projectiles, ricochet     (next)
│   ├── player/                       ← strafe-jump/bhop/slide/wallrun    (next)
│   ├── enemies/                      (next)
│   ├── procgen/                      ← Block assembly, chain branching   (next)
│   ├── meta/                         ← Mempool gacha, ledger, saves      (next)
│   ├── ui/                           (next)
│   └── shared/                       ← pooling, events, utils            (next)
├── _content/                     ← data assets (resource INSTANCES)
│   ├── tracks/    track_genesis_block.tres
│   ├── weapons/   weapon_hashcannon.tres
│   └── parts/     mag_doubletime.tres, core_overclock.tres
├── art/                          ← models, materials, shaders, sfx, music stems
├── scenes/
│   ├── main.tscn / main.gd           ← boot + audio smoke test (prints the grid)
│   └── (motherboard, blocks, gyms…)
├── tests/
│   └── test_rhythm_math.gd           ← godot --headless -s tests/test_rhythm_math.gd
└── docs/
    ├── GDD.md  AUDIO_ARCHITECTURE.md  PROJECT_STRUCTURE.md
```

## Conventions

- **Data vs code:** resource *classes* live in `_core/` (`class_name` + `extends
  Resource`); resource *instances* (the actual guns/parts/tracks) live in `_content/`
  as `.tres`. Designers touch `_content`, programmers touch `_core`.
- **Dependency direction:** `weapons` may reference `audio`; never the reverse.
  `rhythm_math.gd` references nothing (pure), so anything may use it.
- **Script headers:** every file carries purpose + creation date in **DD/MM/YYYY**.
- **Naming:** `snake_case` files, `PascalCase` class names; autoload singletons have
  no `class_name` (the autoload name is the API: `Conductor`).
- **No rhythm from `Time.*`** — all beat logic goes through `Conductor` (enforced in
  review; the one audited exception is the Conductor's dev freewheel clock).
- **Style:** `gdformat`/`gdlint` (gdtoolkit) clean; tabs for indentation (Godot
  default).
- **Verification without the editor:** every `.gd` parses via `gdparse`; rhythm math
  has headless tests; `.tres`/`.tscn` are hand-authorable text. Opening the project in
  the editor will generate `.godot/` caches and `.uid` files — both gitignored or
  harmless to commit.
