# =============================================================================
#  weapon_part.gd — DATAMINED
#  One attachable weapon part. A part carries BOTH combat stat modifiers and an
#  audio profile — the same resource drives stats and sound, so they can never
#  desync. Instances live in res://_content/parts/.
#
#  Created: 07/07/2026
# =============================================================================
class_name WeaponPart
extends Resource


enum Slot { CHASSIS, BARREL, MAGAZINE, CORE, FIRMWARE }

## Which audio fields this part actually overrides on the weapon.
## E.g. a Magazine sets RATIO_AND_GRID, a Core sets KEY_OFFSET.
enum AudioOverride {
	STEM = 1,
	RATIO_AND_GRID = 2,
	KEY_OFFSET = 4,
	FX_SEND = 8,
}

@export var display_name := ""
@export var slot := Slot.BARREL
@export_multiline var flavour_text := ""

@export_group("Combat — multipliers (1 = no change)")
@export var damage_mult := 1.0
@export var spread_mult := 1.0
@export var reload_time_mult := 1.0
@export var projectile_speed_mult := 1.0

@export_group("Combat — additive")
@export var mag_size_delta := 0
@export var ricochet_bounces_delta := 0

@export_group("Audio")
@export_flags("Stem:1", "Ratio+Grid:2", "Key Offset:4", "FX Send:8")
var audio_overrides := 0

## Optional stem override (looping, authored at master tempo, 1-2 bars).
## Empty = keep the chassis stem. Typically only Chassis parts set this.
@export var stem_override: AudioStream

## Fire-grid tempo relative to master BPM. Magazines own this.
@export var bpm_ratio := RhythmMath.BpmRatio.UNISON

## Subdivision the weapon fires on within its ratio'd grid.
@export var fire_subdivision := RhythmMath.Subdivision.BEAT

## Semitone offset applied to impact/ricochet notes. Cores own this.
@export_range(-12, 12) var key_offset_semitones := 0

## Send level (dB) into the shared FX bus (delay/verb). Firmware owns this.
@export_range(-80.0, 10.0) var fx_send_db := -80.0
