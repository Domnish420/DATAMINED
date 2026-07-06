# DATAMINED — Dynamic Audio Engine Architecture

**Version:** 0.1 — Foundation
**Created:** 06/07/2026
**Stack:** Unity 6 + FMOD Studio (FMOD for Unity integration package)

---

## 0. Why FMOD (and not Wwise or native Unity audio)

- **Native Unity audio** has no timeline/beat callback system, no quantized event
  scheduling, and mixer snapshots are too coarse. `AudioSettings.dspTime` +
  `PlayScheduled` could build a conductor, but we'd hand-roll everything FMOD ships.
- **Wwise** is equally capable (Music Segments + MIDI), but FMOD's licensing is friendlier
  for indie budgets, its Unity integration is lighter, and its **quantized instrument
  triggering + timeline beat callbacks** map 1:1 onto our "weapon stems locked to a master
  track" design.
- **Decision: FMOD Studio.** All rhythm truth lives on FMOD's DSP clock; Unity's game
  clock is a *consumer* of that truth, never a source.

---

## 1. The Golden Rule

> **One clock.** The FMOD master music event's timeline is the single source of rhythmic
> truth. Every gameplay system that cares about the beat reads it from the `Conductor`
> (see `Assets/_core/Audio/Conductor.cs`). No gameplay code may derive rhythm from
> `Time.time`, `Time.deltaTime` accumulation, coroutines, or `Invoke`.

Frame time and audio time drift. Unity's `Update` runs at render rate; FMOD's mixer runs
in its own thread at buffer granularity. The Conductor bridges them:
FMOD **timeline beat callbacks** give exact musical positions (on the audio thread), and
the Conductor interpolates between them on the main thread so any frame can ask
*"where in the bar am I, in fractional beats?"*

## 2. System Map

```
┌────────────────────────────  FMOD Studio project  ───────────────────────────┐
│  event:/Music/Master_<Biome>      ← multitrack: Drums/Bass/Keys/Lead stems   │
│    params: Intensity (0-4), Chronoshift (0-1), PlayerHealth (0-1)            │
│  event:/Weapons/Stems/<StemId>    ← one event per weapon stem, quantized     │
│  event:/Impacts/Pitched_<Role>    ← one-shots, param: NoteIndex (0-11)       │
│  snapshot:/Chronoshift            ← LPF + pitch bend + duck on music buses   │
│  buses: Music/ | Music/Stems/Weapons | SFX/Percussive | SFX/Diegetic         │
└───────────────────────────────────────────────────────────────────────────────┘
                    │ timeline beat/marker callbacks (audio thread)
                    ▼
┌── Unity: Assets/_core ───────────────────────────────────────────────────────┐
│  Conductor (singleton MonoBehaviour)                                          │
│    • owns Master music EventInstance                                          │
│    • drains thread-safe callback queue → fires C# events on main thread       │
│    • exposes: SongPositionBeats, CurrentBar, BeatDuration, OnBeat/OnBar/      │
│      OnSixteenth, GetBeatAccuracy(), TimeToNextSubdivision()                  │
│         │                                                                     │
│         ├── WeaponStemController   (starts/stops weapon stem events,          │
│         │                           quantized; gates fire windows)            │
│         ├── ImpactPercussionSystem (pitched ricochet/impact one-shots,        │
│         │                           key-quantized + micro-quantized)          │
│         ├── ChronoshiftSystem      (parry judgment via GetBeatAccuracy,       │
│         │                           drives Chronoshift snapshot + timeScale)  │
│         ├── HashrateSystem         (combo → Intensity parameter)              │
│         └── BeatVisualsDriver      (writes _BeatPhase shader global)          │
└───────────────────────────────────────────────────────────────────────────────┘
```

## 3. The Master Track & Stems (FMOD Studio authoring)

- Each biome/blockchain has one **Master music event** containing all backing stems as
  audio tracks. The **`Intensity`** parameter (driven by Hashrate) automates stem volumes
  — classic vertical layering.
- **Tempo markers** are authored on the event timeline (FMOD emits
  `TIMELINE_BEAT` callbacks with bar, beat, tempo, and time-signature — the Conductor
  never hardcodes BPM; it *reads* it from the callback, so tempo changes mid-song are free).
- **Destination markers + magnet regions** handle horizontal transitions (combat →
  cleared-room → boss) so transitions land on bar boundaries.

### Weapon stems
- One FMOD event per stem (`event:/Weapons/Stems/...`), authored **at master tempo**,
  looping, 1–2 bars long, routed to the `Music/Stems/Weapons` bus.
- Stems don't self-start: `WeaponStemController` starts the stem instance **quantized**
  when the weapon becomes active. Two options, in preference order:
  1. **Author-side:** put the stem's instrument in FMOD with *quantization = 1 bar* — FMOD
     delays the actual audio start to the next bar even though the instance starts now.
  2. **Code-side:** call `Conductor.TimeToNextSubdivision(Bar)` and schedule the start —
     fallback for cases needing dynamic quantization widths.
- Because every stem is at master tempo and started on the grid, and weapon *fire grids*
  are locked BPM ratios (GDD §7.2), all layers stay phase-aligned by construction.
  **We never time-stretch at runtime** in v0.1 — "weapon BPM" changes the *fire grid*
  and which stem variant plays (half-time / normal / double-time recordings), not the
  playback rate. (Runtime stretch via FMOD's pitch+resample tricks degrades quality and
  costs CPU; revisit only if part combinatorics demand it.)

## 4. Sync Shots: how a fired bullet joins the mix

1. Player pulls trigger. `WeaponStemController.TryFire()` asks the Conductor for accuracy
   against this weapon's grid: `GetBeatAccuracy(weapon.GridSubdivision)`.
2. **Within window (±90 ms default):** Sync Shot. The gunshot SFX plays *immediately*
   (input latency is unforgivable in an FPS), but its **musical accent layer** — the note
   that belongs to the mix — is triggered as an FMOD command scheduled on the grid point.
   Perceptually the transient reads as "now" while the tonal layer reads as "on the beat."
   This **split transient/musical-layer trick** is the core sleight of hand of the whole
   game: gameplay stays latency-free, music stays quantized.
3. **Outside window:** normal shot. Immediate SFX only, no accent, reduced damage bonus.
4. Fire-rate gating: automatic weapons don't fire "as fast as possible" — they fire on
   their grid. Holding the trigger schedules the next shot at the next grid point
   (`TimeToNextSubdivision`), which is what makes an SMG *play* sixteenth notes.

## 5. Procedural Ricochet / Impact Percussion

Goal: bullets hitting walls, ricocheting, and killing enemies must sound like intentional
percussion/synth stabs layered on the track — never random noise.

**Pitch quantization (key lock):**
- Each master track carries metadata: root note + scale (e.g. F minor pentatonic), stored
  in the `MusicTrackSO` asset and set as a global.
- Impact events (`event:/Impacts/Pitched_<Role>`) contain a multi-sound of chromatic
  samples (or a single sample repitched via the `NoteIndex` parameter, 0–11 semitones).
- `ImpactPercussionSystem` picks the note: nearest scale degree, biased by context —
  ricochet chains **arpeggiate upward** through the scale (bounce n → scale degree n),
  kill confirms resolve to root or fifth.

**Time micro-quantization:**
- Impacts within **40 ms before** a 16th-note grid point are *delayed* to it; impacts
  just after a grid point play immediately (they read as intentional syncopation).
  Never delay more than ~60 ms or hits feel disconnected from the visual.
- Implementation: schedule via the Conductor's DSP-clock math, not coroutines.

**Anti-mud rules (mix discipline):**
- Voice-limit pitched impacts per 16th (e.g. max 2); excess impacts fall back to an
  unpitched click layer on the `SFX/Percussive` bus.
- Sidechain: `SFX/Percussive` bus ducks 1–2 dB against the master kick (FMOD sidechain
  on the Drums stem) so player percussion sits *in* the mix instead of on top of it.
- Everything pitched routes through one shared delay/reverb return authored per biome, so
  disparate one-shots glue into the same space.

## 6. Chronoshift (Superhot slow-mo) audio

Never slow the music timeline — a stopped groove kills the game's pulse. Instead:
- Trigger the `snapshot:/Chronoshift` snapshot: low-pass filter sweep + slight pitch-down
  + duck on `Music/` buses, full-wet delay throw on the parry impact.
- Gameplay `Time.timeScale` drops to 0.25, but the Conductor and all FMOD scheduling run
  on **unscaled DSP time** — the beat grid stays exactly where it is. Enemies telegraph in
  real musical time; the player experiences "the world slowed but the groove didn't,"
  which is the fantasy.
- On exit, snapshot releases over one beat (`BeatDuration` as release time).

## 7. Threading & lifecycle rules (hard requirements)

1. FMOD timeline callbacks arrive on the **audio thread**. The callback handler may only
   copy structs into a lock-free queue (`ConcurrentQueue`). No Unity API, no allocation
   beyond the struct, no logging in the callback.
2. The Conductor drains the queue in `Update` and fires C# events on the main thread.
3. `EventInstance` handles for stems are created on weapon equip, released on unequip
   (`release()` after `stop(ALLOWFADEOUT)`); never leak instances across scene loads.
4. GC pressure: zero per-shot allocations. Parameter IDs are cached
   (`EventDescription.getParameterDescriptionByName` once, then set by ID).
5. Latency calibration offset (from options) is applied inside `GetBeatAccuracy`, in one
   place only.

## 8. Weapon customization ↔ audio binding

See `docs/PROJECT_STRUCTURE.md` and the ScriptableObjects in `Assets/_core/Weapons/`:

- `WeaponPartSO` = one part. Carries a `StatBlock` (combat) **and** an `AudioProfile`
  (stem event reference, BPM ratio, instrument role, key offset, FX send level).
- `WeaponSO` = chassis + default parts.
- `WeaponRuntimeProfile` = the resolved sum: final stats, final fire grid
  (master BPM × ratio × subdivision), final stem event path, final FX sends. Resolved
  once on equip/part-swap, cached, handed to `WeaponStemController`.

Swapping a Magazine part therefore changes mag size **and** the fire grid; swapping a
Core changes the damage element **and** the key offset of its impact notes. One data
asset, two domains — by construction the sound can never desync from the stats.

## 9. Testing & tooling

- **Editor beat debugger:** overlay showing bar:beat, next grid point, last input delta
  (ms) vs grid — indispensable for tuning windows.
- **Metronome event** (`event:/Debug/Click`) toggleable in dev builds to audibly verify
  Conductor alignment.
- Automated smoke test: start master event, collect 64 beat callbacks, assert interval
  jitter < 1 ms of expected (catches DSP buffer misconfig and integration regressions).
