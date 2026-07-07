# DATAMINED — Game Design Document

**Version:** 0.2 — Godot port
**Created:** 06/07/2026 · **Revised:** 07/07/2026
**Engine:** Godot 4.5, native audio (see docs/AUDIO_ARCHITECTURE.md)
**Platforms:** PC first, console second (via porting partner, e.g. W4 Games)

---

## 1. High Concept

You are a sentient computer chip jacked into hostile blockchains, mining crypto by force.
DATAMINED is a **Metroidvania Roguelike FPS Loot-Shooter** where the soundtrack is not
background music — it is the combat system. Every weapon is an instrument with its own
BPM and musical stem. Every bullet impact, ricochet, and parry is a percussion hit layered
over the master track. The player doesn't just fight to the music; **the player performs
the music by fighting.**

**Vibe references:**
- **Audio:** High-energy House Funk / Rally — Klaus Veen, Star Junk 95
- **Visuals:** High-framerate, ray-traced retro. CRT-era geometry with modern light transport.
- **Movement:** Quake strafe-jumping, Doom (2016/Eternal) speed, Ghostrunner parkour
- **Combat feel:** Enter the Gungeon weapon variety × Superhot chronoshift
- **Structure:** Roguelike runs nested inside a persistent Metroidvania overworld

---

## 2. Design Pillars

Every feature must serve at least one pillar. If it serves none, cut it.

1. **The Gun Is the Instrument.** Firing a weapon plays its stem in time with the master
   track. A player who shoots on the grid sounds *good* — and is mechanically rewarded
   for it. Weapon choice is genre choice; a loadout is a mix.
2. **Momentum Is Sacred.** Nothing may bring the player to a dead stop that the player
   didn't cause. All interactions (looting, doors, dialogue, chests) are drive-by or
   toggled, never modal.
3. **The Beat Is the Truth.** One clock (the Conductor, driven by the audio clock) rules
   everything rhythmic: weapon fire windows, parry judgment, enemy attack telegraphs,
   environment animation, shader pulses. No gameplay system reads `Time.time` for rhythm.
4. **Loot You Can Hear.** Every weapon part changes both stats *and* sound. A player
   should be able to close their eyes and know what mods a weapon carries.

---

## 3. Core Loops

### 3.1 Second-to-second (Combat)
Move fast → fire on-beat for bonus damage/effects → parry telegraphed attacks on-beat to
trigger **Chronoshift** → time dilates, enemy weak points expose, player repositions →
kill confirms land as musical accents → combo (the **Hashrate meter**) rises, adding stems
to the mix.

### 3.2 Minute-to-minute (The Run)
Enter a **Block** (procedurally assembled combat zone on the blockchain) → clear rooms,
collect crypto and weapon parts → beat the Block's **Validator** (miniboss) → choose the
next Block from a branching chain → death ends the run, banked crypto persists.

### 3.3 Hour-to-hour (The Ledger / Metroidvania layer)
The persistent overworld — **the Motherboard** — connects blockchain entry points.
Permanent movement/hardware upgrades (double-jump chip, grapple bus, overclock dash)
unlock traversal gates Metroidvania-style, opening new blockchains (biomes/genres) with
new master tracks, weapon part pools, and bosses.

### 3.4 Meta (Gacha, non-monetized)
Banked crypto is spent at the **Mempool**, an in-game gacha terminal, to unlock weapon
parts, mods, and skins. **No real-money purchases, ever.** Gacha is purely a slot-machine
*presentation* of progression: pity counters, targetable banners per weapon family, and
duplicate parts convert to crafting dust. Rates and pity are shown to the player in full.

---

## 4. Movement

- **Base:** Air-strafe acceleration (Quake CPM-style curves), bunny-hop speed retention,
  configurable auto-hop.
- **Parkour verbs:** wall-run, slide (retains momentum, lowers hitbox), ledge vault,
  rail-grind on data buses.
- **Rhythm hook:** landing a jump on the beat refunds a small speed boost ("clock-sync").
  Optional, never required — movement must feel great for arrhythmic players.
- **Tuning target:** ~9–14 m/s ground, uncapped skill ceiling in air.

## 5. Combat

### 5.1 On-beat fire
Every weapon has a **fire grid** derived from its BPM ratio (see §7). Shots within the
timing window (default ±90 ms, shrinking at higher difficulty) are **Sync Shots**:
+damage, tighter spread, and they trigger the weapon's stem accent. Off-beat shots still
work — this is a shooter first — but sound and hit softer.

### 5.2 Chronoshift (Superhot-style parry)
Enemy attacks telegraph **on the grid** (always resolving on a downbeat). Parrying in the
beat window triggers Chronoshift:
- Time scale drops to ~0.25 for 1 bar of *musical* time (the music pitches/filters down
  via audio-bus effects instead of slowing playback — see Audio Architecture doc §6).
- Enemy weak points (exposed **private keys**) become targetable for crit damage.
- Chaining parries extends the window and escalates the music's Intensity parameter.

### 5.3 Hashrate (combo/intensity)
Kills, sync shots, parries, and near-misses feed the Hashrate meter (decays over time).
Hashrate drives stem layering: higher tiers unmute additional sub-streams of the master
track (drums → bass → keys → lead). The room *audibly* escalates as the player
plays well.

## 6. Enemies (initial roster direction)

All enemies attack **on the grid** so their telegraphs are readable by ear:

| Enemy | Role | Rhythmic identity |
|---|---|---|
| Dust Node | fodder, swarms | attacks on quarter notes |
| Miner Drone | ranged pressure | fires 3-shot bursts on the "and" (offbeats) |
| Firewall | shielded tank | shield drops for 1 beat every 2 bars |
| Validator (miniboss) | block gatekeeper | phase changes on 8-bar boundaries |
| 51% Attack (boss) | run climax | steals the player's stems phase by phase |

## 7. Weapons — The Instrument System

### 7.1 Anatomy
Every weapon = **Chassis** + parts in fixed slots:

| Slot | Combat effect | Audio effect |
|---|---|---|
| **Chassis** | archetype (pistol/SMG/shotgun/launcher/beam), base stats | instrument role (kick/snare/hat/bass/lead/stab) + base stem |
| **Barrel** | damage, range, spread | timbre layer (saturation, filter profile) |
| **Magazine** | mag size, reload | **BPM ratio** (fire grid: ×½, ×¾, ×1, ×1½, ×2 of master BPM) |
| **Core** | element/status (short, corrupt, freeze) | key/scale offset for impact & ricochet notes |
| **Firmware (mod chip)** | unique behavior (ricochet+, homing, chain) | FX send (delay, sidechain, bitcrush) |

### 7.2 The BPM-ratio rule (critical)
Weapons never have arbitrary BPMs. A weapon's tempo is always a **locked ratio of the
master track's BPM** (×0.5, ×0.75, ×1, ×1.5, ×2). This is what keeps a three-weapon
loadout sounding like a polyrhythmic groove instead of noise, and it means stems recorded
at the master tempo can be reused everywhere. Fire *rate* in seconds is derived:
`60 / (masterBPM × ratio × subdivision)`. Changing a Magazine part audibly changes the
weapon from, say, a four-on-the-floor kick to a double-time hat pattern.

### 7.3 Ricochet & impact percussion
Bullet impacts, ricochets, and enemy deaths emit **pitched one-shots quantized to the
song's key and micro-quantized to the grid** (details in Audio Architecture §5). Ricochet
chains arpeggiate: each successive bounce steps up the current scale.

### 7.4 Loot rarity
Common → Rare → Epic → **Bootleg** (highest; intentionally "cracked" parts with rule-
breaking behaviors, e.g. a magazine with a swing/shuffle grid).

## 8. Progression & Economy

- **Crypto (soft currency):** dropped in runs, banked on death, spent at the Mempool gacha.
- **Proof-of-Work (meta currency):** boss kills only; buys permanent Motherboard hardware
  (movement/traversal unlocks).
- **Crafting dust:** duplicate gacha parts; targets specific part rerolls.
- **Loadout:** 3 weapon slots (a "mix" of 3 stems max) + 1 firmware wildcard.

## 9. Rendering & Aesthetic

- **"Ray-traced retro":** low-poly, big-texel geometry lit with modern real-time GI
  and reflections — Godot Forward+ with SDFGI + SSR/SSAO delivers the look without
  hardware RT; min-spec falls back to baked lightmaps + VoxelGI. The audio and
  gameplay layers are render-agnostic.
- Emissive surfaces pulse on the Conductor's bar/beat events (a `beat_phase` shader
  global written by a visuals driver each frame).
- Performance budget: 120 fps target on mid PC; rhythm games die at unstable framerates.

## 10. Anti-frustration & Accessibility

- **Latency calibration** on first boot (audio + input offset test, stored per device).
- **Assist options:** widen beat windows, visual-only beat indicator (waveform HUD ring),
  disable screen pulse effects, arrhythmic mode (sync bonuses granted on cooldown instead).
- Off-beat play is always *viable* — rhythm mastery is the power curve, not the entry fee.

## 11. Out of Scope for v0.1

Multiplayer, real-money anything, user-generated tracks (licensing/beat-mapping pipeline
is designed to allow this later — stems + BPM metadata are data-driven), photo mode.
