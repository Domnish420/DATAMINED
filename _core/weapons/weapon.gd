# =============================================================================
#  weapon.gd — DATAMINED
#  A weapon chassis: base combat stats, base musical identity, and the part
#  loadout. resolve() folds chassis + parts into a WeaponRuntimeProfile — the
#  single object combat AND audio systems read from. Instances live in
#  res://_content/weapons/.
#
#  Created: 07/07/2026
# =============================================================================
class_name Weapon
extends Resource


@export var display_name := ""
@export var role := WeaponRuntimeProfile.Role.KICK

@export_group("Base combat stats")
@export var base_damage := 10.0
@export var base_spread_degrees := 2.0
@export var base_reload_seconds := 1.5
@export var base_mag_size := 12
@export var projectile_speed := 90.0

@export_group("Base audio")
## Looping stem, authored at master tempo, 1-2 bars.
@export var base_stem: AudioStream
## One-shot musical accent fired on Sync Shots (a stab/hit in the stem's voice).
@export var base_accent: AudioStream
@export var base_bpm_ratio := RhythmMath.BpmRatio.UNISON
@export var base_fire_subdivision := RhythmMath.Subdivision.BEAT

@export_group("Loadout (one part per slot)")
@export var equipped_parts: Array[WeaponPart] = []


## Fold chassis + parts into the final profile. Called on equip and on every
## part swap; the result is cached by the owner, never rebuilt per-frame.
func resolve() -> WeaponRuntimeProfile:
	var p := WeaponRuntimeProfile.new()
	p.display_name = display_name
	p.role = role
	p.damage = base_damage
	p.spread_degrees = base_spread_degrees
	p.reload_seconds = base_reload_seconds
	p.mag_size = base_mag_size
	p.projectile_speed = projectile_speed
	p.stem = base_stem
	p.accent = base_accent
	p.bpm_ratio = base_bpm_ratio
	p.fire_subdivision = base_fire_subdivision

	for part in equipped_parts:
		if part == null:
			continue

		# Combat: multipliers compose, deltas add.
		p.damage *= part.damage_mult
		p.spread_degrees *= part.spread_mult
		p.reload_seconds *= part.reload_time_mult
		p.projectile_speed *= part.projectile_speed_mult
		p.mag_size += part.mag_size_delta
		p.ricochet_bounces += part.ricochet_bounces_delta

		# Audio: parts only touch the fields they declare ownership of.
		var f := part.audio_overrides
		if f & WeaponPart.AudioOverride.STEM and part.stem_override != null:
			p.stem = part.stem_override
		if f & WeaponPart.AudioOverride.RATIO_AND_GRID:
			p.bpm_ratio = part.bpm_ratio
			p.fire_subdivision = part.fire_subdivision
		if f & WeaponPart.AudioOverride.KEY_OFFSET:
			p.key_offset_semitones += part.key_offset_semitones
		if f & WeaponPart.AudioOverride.FX_SEND:
			p.fx_send_db = maxf(p.fx_send_db, part.fx_send_db)

	p.mag_size = maxi(1, p.mag_size)
	return p
