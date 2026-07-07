# =============================================================================
#  rhythm_math.gd — DATAMINED
#  Pure, stateless rhythm math + shared musical enums. No engine/audio deps so
#  every function here is unit-testable headlessly (tests/test_rhythm_math.gd).
#  The Conductor and all gameplay systems call through this — one implementation
#  of grid math, everywhere.
#
#  Created: 07/07/2026
# =============================================================================
class_name RhythmMath


## Grid resolutions gameplay can sync against.
enum Subdivision { BAR, BEAT, EIGHTH, SIXTEENTH }

## Weapon tempo is ALWAYS a locked ratio of the master track BPM (GDD §7.2).
## This is what keeps a three-weapon loadout polyrhythmic instead of noisy.
enum BpmRatio { HALF, THREE_QUARTER, UNISON, ONE_AND_HALF, DOUBLE }


static func ratio_multiplier(ratio: BpmRatio) -> float:
	match ratio:
		BpmRatio.HALF: return 0.5
		BpmRatio.THREE_QUARTER: return 0.75
		BpmRatio.ONE_AND_HALF: return 1.5
		BpmRatio.DOUBLE: return 2.0
		_: return 1.0


## Size of one grid step, in beats.
static func step_in_beats(subdivision: Subdivision, beats_per_bar: int = 4) -> float:
	match subdivision:
		Subdivision.BAR: return float(beats_per_bar)
		Subdivision.EIGHTH: return 0.5
		Subdivision.SIXTEENTH: return 0.25
		_: return 1.0


## Signed offset (ms) of `song_position_beats` from the nearest grid point.
## Negative = early, positive = late.
static func beat_accuracy_ms(
		song_position_beats: float, bpm: float,
		subdivision: Subdivision, beats_per_bar: int = 4) -> float:
	var step := step_in_beats(subdivision, beats_per_bar)
	var nearest := roundf(song_position_beats / step) * step
	return (song_position_beats - nearest) * beat_duration_ms(bpm)


## Seconds until the next grid point of the subdivision.
static func time_to_next_subdivision(
		song_position_beats: float, bpm: float,
		subdivision: Subdivision, beats_per_bar: int = 4) -> float:
	var step := step_in_beats(subdivision, beats_per_bar)
	var next := ceilf(song_position_beats / step) * step
	if is_equal_approx(next, song_position_beats):
		next += step
	return (next - song_position_beats) * (60.0 / bpm)


## Seconds between shots on a weapon's grid, derived — never authored:
## 60 / (master_bpm * ratio * subdivisions_per_beat).
static func seconds_per_shot(
		master_bpm: float, ratio: BpmRatio, subdivision: Subdivision) -> float:
	var effective_bpm := master_bpm * ratio_multiplier(ratio)
	var per_beat := 1.0
	match subdivision:
		Subdivision.BAR: per_beat = 0.25  # one shot per bar in 4/4
		Subdivision.EIGHTH: per_beat = 2.0
		Subdivision.SIXTEENTH: per_beat = 4.0
		_: per_beat = 1.0
	return 60.0 / (effective_bpm * per_beat)


static func beat_duration_ms(bpm: float) -> float:
	return 60_000.0 / bpm


## Nearest in-key chromatic note (0-11 semitones above C) for a scale degree.
## Ricochet chains pass the bounce index as `degree` to arpeggiate up the scale.
static func note_for_degree(
		root_note: int, scale_semitones: Array[int],
		degree: int, key_offset_semitones: int = 0) -> int:
	var step: int = scale_semitones[absi(degree) % scale_semitones.size()]
	return posmod(root_note + step + key_offset_semitones, 12)


## pitch_scale multiplier for an AudioStreamPlayer to transpose a C-rooted
## sample up `semitones` (equal temperament).
static func semitones_to_pitch_scale(semitones: int) -> float:
	return pow(2.0, float(semitones) / 12.0)
