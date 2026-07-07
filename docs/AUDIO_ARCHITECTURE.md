# DATAMINED — Dynamic Audio Engine Architecture

**Version:** 0.2 — Godot port
**Created:** 06/07/2026 · **Revised:** 07/07/2026
**Stack:** Godot 4.5, native audio (no middleware)

---

## 0. Why native Godot audio (and not FMOD/Wwise)

v0.1 of this document targeted Unity + FMOD. We switched engines specifically so the
entire project — scenes, resources, scripts, *and* audio wiring — is plain text that can
be authored, diffed, and verified headlessly. FMOD Studio and Wwise are GUI authoring
tools, which breaks that workflow, and Godot 4.3+ closed most of the feature gap we
needed middleware for:

- **`AudioStreamSynchronized`** — up to 32 sub-streams playing sample-locked, with
  per-stream volume: vertical stem layering, natively.
- **`AudioStreamInteractive`** — clip graph with beat/bar-quantized transitions:
  horizontal re-sequencing (combat → cleared → boss), natively.
- **Audio bus layout as a text resource** (`default_bus_layout.tres`) with per-bus
  effects (LPF, pitch shift, delay, sidechain compressor) toggleable from code.

What we give up: FMOD's authored timeline beat callbacks and per-event quantization.
Both are replaced by our own **Conductor** clock — which we'd have wanted as the single
source of truth anyway.

## 1. The Golden Rule

> **One clock.** The Conductor (autoload, `_core/audio/conductor.gd`) is the single
> source of rhythmic truth. It derives song position from the **audio clock**:
>
> `t = get_playback_position() + AudioServer.get_time_since_last_mix() − AudioServer.get_output_latency()`
>
> (the documented Godot pattern for sample-accurate sync, made monotonic because mix
> time reports in buffer-sized steps). No gameplay system may derive rhythm from
> `_process` delta accumulation, timers, or `Time.*`.

The Conductor exposes:
- `song_position_beats` — continuous fractional beat position, updated every frame
- signals: `beat(bar, beat_in_bar)`, `bar_started(bar)`, `sixteenth(index)`
- `beat_accuracy_ms(subdivision)` — signed ms offset from the nearest grid point
  (parry/sync-shot judgment; latency calibration applied here and only here)
- `time_to_next(subdivision)` — for scheduling quantized starts
- **Freewheel mode** — no audio asset yet? The clock runs silently at the track's BPM
  so rhythm gameplay is testable before any music is authored (dev-only, clearly logged).

All pure math lives in **`RhythmMath`** (`_core/audio/rhythm_math.gd`) — a static,
engine-independent class covered by headless unit tests (`tests/test_rhythm_math.gd`,
run with `godot --headless -s tests/test_rhythm_math.gd`).

## 2. System Map

```
┌─ Audio bus layout (default_bus_layout.tres) ─────────────────────────────┐
│  Master ← Music ← WeaponStems, Percussive, FX                            │
│  (Chronoshift toggles LPF+pitch effects on Music; sidechain on           │
│   Percussive keyed off the drum stem)                                    │
└───────────────────────────────────────────────────────────────────────────┘
              ▲
┌─ res://_core/audio ───────────────────────────────────────────────────────┐
│  Conductor (autoload)                                                     │
│    • AudioStreamPlayer → MusicTrack.master_stream                        │
│      (AudioStreamSynchronized: drums/bass/keys/lead sub-streams)          │
│    • audio-clock position → beat/bar/16th signals + accuracy queries      │
│         │                                                                 │
│         ├── WeaponStemController  (per weapon: stem loop started on bar   │
│         │                          boundary, sync-shot verdicts, accents) │
│         ├── ImpactPercussionSystem (pitched ricochet/impact one-shots)    │  ← next
│         ├── ChronoshiftSystem      (parry judgment, bus FX, time_scale)   │  ← next
│         └── HashrateSystem         (combo → stem layer volumes)           │  ← next
└───────────────────────────────────────────────────────────────────────────┘
              ▲ data
┌─ res://_content ──────────────────────────────────────────────────────────┐
│  tracks/*.tres   MusicTrack: stream, BPM, beats/bar, key + scale          │
│  weapons/*.tres  Weapon: chassis stats, stem, accent, default parts       │
│  parts/*.tres    WeaponPart: StatBlock + AudioProfile in one resource     │
└───────────────────────────────────────────────────────────────────────────┘
```

## 3. The Master Track & Stems

- Each biome's track is a **`MusicTrack` resource**: BPM, time signature, key/scale
  metadata, and a `master_stream` — an **`AudioStreamSynchronized`** whose sub-streams
  are the backing stems (drums, bass, keys, lead), all bounced at the same tempo/length.
- **Vertical layering:** HashrateSystem maps combo tiers to
  `set_sync_stream_volume(i, db)` — stems fade in as the player plays well.
- **Horizontal transitions:** wrap sections in an **`AudioStreamInteractive`** with
  transitions quantized to the next bar (switch on room-clear, boss phases). v0.1 ships
  a single looped section; the resource swap is non-breaking later.
- **BPM is data** (`MusicTrack.bpm`), not read from callbacks like FMOD provided.
  Tempo changes mid-song are out of scope for v0.1; the planned path is a tempo-map
  array `[(beat, bpm), ...]` on MusicTrack consumed by the Conductor.

### Weapon stems
- Each weapon's stem is a looping `AudioStream` (1–2 bars, authored at master tempo)
  played by its `WeaponStemController` on the **WeaponStems bus**.
- **Quantized start:** `bind()` arms the stem; the Conductor's next `bar_started`
  signal actually starts playback, so stems always enter phase-aligned.
- Weapon "BPM" never time-stretches audio. The **BPM-ratio rule** (GDD §7.2) changes
  the *fire grid* (×½ … ×2 of master BPM) and which stem variant plays. All layers stay
  phase-locked by construction.

## 4. Sync Shots: how a fired bullet joins the mix

1. Trigger pull → `WeaponStemController.try_fire()` asks the Conductor:
   `beat_accuracy_ms(profile.fire_subdivision)`.
2. **Within window (±90 ms default):** Sync Shot. The gunshot **transient** plays
   immediately elsewhere (input latency is unforgivable in an FPS). The **musical
   accent** (a stab in the stem's voice) is scheduled onto the grid point — just-late
   inputs play it instantly, early inputs wait out `time_to_next()` on an
   `ignore_time_scale` timer. Perceptually the shot reads as "now" while the music
   reads as "on the beat." **This split transient/musical-layer trick is the core
   sleight of hand of the whole game.**
3. **Outside window:** normal shot — immediate SFX only, no accent, no damage bonus.
4. **Fire-rate gating:** automatics fire *on their grid*, not "as fast as possible" —
   the next shot is scheduled at `time_to_next(subdivision)`. That is what makes an
   SMG play sixteenth notes. Interval math: `RhythmMath.seconds_per_shot()`.

## 5. Procedural Ricochet / Impact Percussion

Bullets hitting walls, ricocheting, and killing enemies must sound like intentional
percussion layered on the track — never random noise. (`ImpactPercussionSystem`, next
milestone; the math it needs already exists and is tested.)

**Pitch quantization (key lock):**
- `MusicTrack` carries `root_note` + `scale_semitones` (default minor pentatonic).
- Impact one-shots are C-rooted samples repitched via
  `pitch_scale = RhythmMath.semitones_to_pitch_scale(note)` on the emitting
  `AudioStreamPlayer3D`.
- Note selection: `RhythmMath.note_for_degree(root, scale, degree, weapon_key_offset)`.
  Ricochet chains pass the bounce index as the degree — **each bounce arpeggiates up
  the scale**; kill confirms resolve to the root.

**Time micro-quantization:**
- Impacts landing within **40 ms before** a 16th grid point are delayed onto it
  (`time_to_next(SIXTEENTH)`); impacts just after a grid point play immediately —
  they read as intentional syncopation. Never delay more than ~60 ms or the sound
  detaches from the visual.

**Anti-mud rules (mix discipline):**
- Voice-limit pitched impacts (max 2 per 16th); overflow falls back to an unpitched
  click layer.
- **Percussive bus** carries a sidechain compressor keyed off the drum stem, ducking
  player percussion 1–2 dB under the kick so it sits *in* the mix, not on top.
- All pitched one-shots share one delay/reverb return on the **FX bus**, authored per
  biome, so disparate hits glue into the same space.

## 6. Chronoshift (Superhot slow-mo) audio

Never slow the music — a stopped groove kills the game's pulse. Godot makes the right
thing the easy thing: **`Engine.time_scale` does not affect the audio mix.**

- Parry judged via `Conductor.is_on_beat(BEAT, window)` → `Engine.time_scale = 0.25`
  for one bar of *musical* time (`4 × Conductor.beat_duration()` real seconds, tracked
  on an `ignore_time_scale` timer).
- The **Music bus** gets its LPF + pitch-shift effects enabled
  (`AudioServer.set_bus_effect_enabled`) for the duration — the world sounds submerged
  while the grid keeps exactly real time. Enemies keep telegraphing in musical time.
- On exit, effects release over one beat.

## 7. Lifecycle & performance rules (hard requirements)

1. Nothing rhythmic reads `Time.*` or accumulates `delta` — Conductor only.
   (One audited exception: the Conductor's own dev freewheel clock.)
2. The Conductor runs at `process_priority = -1000` so beat state is valid before any
   consumer's `_process`.
3. Zero per-shot allocations on the hot path: stream players are created once per
   weapon slot in `_ready()`, never per shot; verdicts reuse small dictionaries or
   move to a preallocated struct-style object if profiling demands.
4. Stems stop with a fade (volume ramp) before `stop()` to avoid clicks; players are
   freed with their weapon node.
5. `driver/output_latency = 15 ms` in project settings; raise only if the target
   hardware crackles. Latency calibration (options screen) writes
   `Conductor.input_latency_offset_ms`.

## 8. Weapon customization ↔ audio binding

One resource, two domains — sound can never desync from stats (see
`_core/weapons/weapon_part.gd`):

- **`WeaponPart`** carries combat modifiers *and* an audio profile, plus
  `audio_overrides` flags declaring which audio fields the part owns
  (Magazine → ratio+grid, Core → key offset, Firmware → FX send, Chassis → stem).
- **`Weapon.resolve()`** folds chassis + parts into a **`WeaponRuntimeProfile`**:
  final stats, final stem/accent streams, final fire grid, final key offset. Resolved
  once per equip/part-swap, cached, handed to combat and `WeaponStemController` alike.

Swapping a Magazine changes mag size **and** the fire grid (kick → double-time hats);
swapping a Core changes the damage element **and** the key of its impact notes.

## 9. Testing & tooling

- **Headless unit tests:** `godot --headless -s tests/test_rhythm_math.gd` covers all
  grid/accuracy/interval/pitch math. Wire into CI once a runner has a Godot binary.
- **Smoke scene:** `scenes/main.tscn` starts the demo track (freewheeling until real
  audio lands) and prints `bar : beat` lines plus a resolved demo weapon — run the
  project and watch the grid tick.
- **Planned:** debug overlay showing bar:beat, next grid point, and last input delta
  vs grid (ms) — indispensable for tuning windows; metronome click toggle.
