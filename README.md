# DATAMINED

A Metroidvania Roguelike FPS Loot-Shooter where the soundtrack **is** the combat system.
You are a sentient computer chip breaking through blockchains to mine crypto — every
weapon is an instrument with its own BPM ratio and musical stem, and every bullet impact,
ricochet, and parry lands as percussion layered over the master track.

**Engine:** Unity 6 + FMOD Studio · **Platforms:** PC first, console second

## Documentation

| Doc | Contents |
|---|---|
| [docs/GDD.md](docs/GDD.md) | Game Design Document — pillars, loops, combat, weapons-as-instruments, progression, gacha |
| [docs/AUDIO_ARCHITECTURE.md](docs/AUDIO_ARCHITECTURE.md) | Dynamic audio engine — Conductor design, stem quantization, procedural ricochet percussion, Chronoshift |
| [docs/PROJECT_STRUCTURE.md](docs/PROJECT_STRUCTURE.md) | Folder hierarchy and conventions (all core systems under `Assets/_core/`) |

## Foundation code (`Assets/_core/`)

- `Audio/Conductor.cs` — the master rhythm clock (FMOD timeline callbacks → main-thread beat events, fractional-beat queries, parry/sync-shot judgment)
- `Audio/WeaponStemController.cs` — quantized weapon stem playback + Sync Shot verdicts
- `Audio/Data/MusicTrackSO.cs` — per-biome track metadata (key/scale for pitched impacts)
- `Weapons/Data/WeaponPartSO.cs` — weapon parts: one asset carries combat stats **and** audio profile
- `Weapons/Data/WeaponSO.cs` — chassis + parts → `Resolve()`
- `Weapons/Data/WeaponRuntimeProfile.cs` — the resolved stats/audio the game reads

> Scripts assume the [FMOD for Unity](https://www.fmod.com/unity) integration package
> is installed. The Unity project itself (ProjectSettings, Packages) is created in the
> next step — this commit establishes architecture, data model, and core systems.
