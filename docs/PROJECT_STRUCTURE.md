# DATAMINED — Project Structure

**Version:** 0.1 — Foundation
**Created:** 06/07/2026

All core scripts and systems live under a root **`_core`** folder inside `Assets/`.
The underscore keeps it sorted to the top of the Project window and cleanly separates
*our systems* from imported packages, art, and third-party assets.

```
DATAMINED/
├── Assets/
│   ├── _core/                        ← ALL first-party code & core systems
│   │   ├── Audio/
│   │   │   ├── Conductor.cs              ← master rhythm clock (THE clock)
│   │   │   ├── WeaponStemController.cs   ← quantized stem playback + fire windows
│   │   │   ├── ImpactPercussionSystem.cs ← pitched ricochet/impact one-shots
│   │   │   ├── ChronoshiftSystem.cs      ← parry judgment, snapshot, timescale
│   │   │   ├── HashrateSystem.cs         ← combo → Intensity parameter
│   │   │   └── Data/
│   │   │       └── MusicTrackSO.cs       ← per-biome track: event ref, key, scale
│   │   ├── Weapons/
│   │   │   ├── WeaponController.cs       ← input, fire grid gating, feedback
│   │   │   ├── ProjectileSystem.cs       ← pooled projectiles, ricochet logic
│   │   │   └── Data/
│   │   │       ├── WeaponSO.cs           ← chassis definition + default parts
│   │   │       ├── WeaponPartSO.cs       ← part: StatBlock + AudioProfile
│   │   │       └── WeaponRuntimeProfile.cs ← resolved parts → final stats/audio
│   │   ├── Player/
│   │   │   ├── MovementController.cs     ← strafe-jump/bhop/slide/wallrun
│   │   │   └── PlayerState.cs
│   │   ├── Enemies/
│   │   ├── Procgen/                      ← Block assembly, chain branching
│   │   ├── Meta/                         ← Mempool gacha, ledger, save system
│   │   ├── UI/
│   │   └── Shared/                       ← pooling, events, service locator, utils
│   ├── _content/                     ← game data assets (SO instances)
│   │   ├── Weapons/  Parts/  Tracks/  Enemies/  Blocks/
│   ├── Art/                          ← models, materials, shaders, VFX
│   ├── FMODBanks/                    ← built FMOD banks (streaming assets config)
│   ├── Plugins/                      ← FMOD for Unity, third-party
│   ├── Scenes/
│   │   ├── Boot.unity  Motherboard.unity  Gym_Audio.unity  Gym_Movement.unity
│   └── Settings/                     ← render pipeline, input actions
├── FMODProject/                      ← the FMOD Studio project (source of banks)
│   ├── Events/ (Music, Weapons, Impacts, Debug)  Banks/  Metadata/
├── docs/
│   ├── GDD.md  AUDIO_ARCHITECTURE.md  PROJECT_STRUCTURE.md
├── Packages/
└── ProjectSettings/
```

## Conventions

- **Assembly definitions:** `_core` gets `DATAMINED.Core.asmdef`; subfolders that grow
  large (Audio, Procgen) get their own asmdefs referencing Core. Keeps compile times sane
  and dependencies honest (e.g. `Weapons` may reference `Audio`; never the reverse).
- **Data vs code:** ScriptableObject *classes* live in `_core/**/Data/`; ScriptableObject
  *instances* (the actual guns/parts/tracks) live in `_content/`. Designers touch
  `_content`, programmers touch `_core`.
- **Script headers:** every file carries a header with purpose and creation date in
  **DD/MM/YYYY** format.
- **Naming:** `SO` suffix for ScriptableObject classes, `System` for scene-level services,
  `Controller` for per-entity behaviours.
- **No rhythm from Time.time** — all beat logic goes through `Conductor` (enforced by
  code review; a Roslyn analyzer rule is a v0.2 nicety).
