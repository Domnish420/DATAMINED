# =============================================================================
#  weapon_runtime_profile.gd — DATAMINED
#  The resolved sum of chassis + parts: final combat stats and final audio
#  identity in one place. Produced by Weapon.resolve(), consumed by the
#  weapon controller (combat) and WeaponStemController (audio).
#
#  Created: 07/07/2026
# =============================================================================
class_name WeaponRuntimeProfile
extends RefCounted


enum Role { KICK, SNARE, HAT, BASS, LEAD, STAB }

# Identity
var display_name := ""
var role := Role.KICK

# Combat
var damage := 10.0
var spread_degrees := 2.0
var reload_seconds := 1.5
var mag_size := 12
var projectile_speed := 90.0
var ricochet_bounces := 0

# Audio
var stem: AudioStream
var accent: AudioStream
var bpm_ratio := RhythmMath.BpmRatio.UNISON
var fire_subdivision := RhythmMath.Subdivision.BEAT
var key_offset_semitones := 0
var fx_send_db := -80.0


## Seconds between shots on this weapon's grid, derived — never authored.
func seconds_per_shot(master_bpm: float) -> float:
	return RhythmMath.seconds_per_shot(master_bpm, bpm_ratio, fire_subdivision)
