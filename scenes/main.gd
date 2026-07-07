# =============================================================================
#  main.gd — DATAMINED
#  Boot scene: audio smoke test. Loads the demo track, starts the Conductor
#  (freewheeling if no audio asset is authored yet), and prints the grid so
#  you can watch bars/beats tick in the output panel. Replace with the real
#  boot flow once the Motherboard scene exists.
#
#  Created: 07/07/2026
# =============================================================================
extends Node


const DEMO_TRACK := preload("res://_content/tracks/track_genesis_block.tres")
const DEMO_WEAPON := preload("res://_content/weapons/weapon_hashcannon.tres")


func _ready() -> void:
	Conductor.beat.connect(_on_beat)
	Conductor.play_track(DEMO_TRACK)

	var profile: WeaponRuntimeProfile = DEMO_WEAPON.resolve()
	print("Resolved '%s': damage=%.1f mag=%d fires every %.3fs at %.0f BPM" % [
		profile.display_name,
		profile.damage,
		profile.mag_size,
		profile.seconds_per_shot(DEMO_TRACK.bpm),
		DEMO_TRACK.bpm,
	])


func _on_beat(bar: int, beat_in_bar: int) -> void:
	print("bar %d : beat %d   (pos %.3f beats)" % [
		bar, beat_in_bar, Conductor.song_position_beats])
