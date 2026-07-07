# =============================================================================
#  weapon_stem_controller.gd — DATAMINED
#  Owns stem playback for one equipped weapon. Starts the stem loop quantized
#  to the next bar, gates fire timing against the Conductor, and reports Sync
#  Shot verdicts. One instance per weapon slot; add as a child of the weapon.
#
#  The gunshot TRANSIENT always plays immediately elsewhere (input latency is
#  unforgivable in an FPS) — only the MUSICAL layer is quantized. That split
#  is the core sleight of hand of the whole game (audio doc §4).
#
#  Created: 07/07/2026
# =============================================================================
class_name WeaponStemController
extends Node


## Sync Shot timing window, ms either side of the grid point.
## Difficulty/assist settings scale this.
@export var sync_window_ms := 90.0

var profile: WeaponRuntimeProfile

var _stem_player: AudioStreamPlayer
var _accent_player: AudioStreamPlayer
var _pending_start := false


func _ready() -> void:
	_stem_player = AudioStreamPlayer.new()
	_stem_player.name = "StemLoop"
	_stem_player.bus = "WeaponStems"
	add_child(_stem_player)

	_accent_player = AudioStreamPlayer.new()
	_accent_player.name = "Accent"
	_accent_player.bus = "WeaponStems"
	add_child(_accent_player)

	Conductor.bar_started.connect(_on_bar_started)


## Call on weapon equip / after any part swap.
func bind(new_profile: WeaponRuntimeProfile) -> void:
	unbind()
	profile = new_profile
	_stem_player.stream = profile.stem
	_accent_player.stream = profile.accent
	# Quantized start: don't play now — arm it, the next bar boundary fires it.
	_pending_start = profile.stem != null


func unbind() -> void:
	_pending_start = false
	if _stem_player.playing:
		_stem_player.stop()


## Called by the weapon controller on trigger pull. Returns a verdict dict:
## { "sync": bool, "offset_ms": float }.
func try_fire() -> Dictionary:
	var offset_ms := Conductor.beat_accuracy_ms(profile.fire_subdivision)
	var is_sync := absf(offset_ms) <= sync_window_ms

	if is_sync and profile.accent != null:
		# Musical accent: schedule on the grid point so it lands in the mix
		# even when the input was a few ms early/late.
		var wait := Conductor.time_to_next(profile.fire_subdivision)
		if offset_ms > 0.0 or wait > 0.06:
			_accent_player.play()          # just past the grid: play now
		else:
			get_tree().create_timer(wait, true, false, true).timeout.connect(
					_accent_player.play)   # ignore_time_scale: chronoshift-proof

	return {"sync": is_sync, "offset_ms": offset_ms}


## 0..1 recent-fire activity; fades the stem loop so idle weapons drop out
## of the mix. Call from the weapon controller's update.
func set_activity(t: float) -> void:
	_stem_player.volume_db = linear_to_db(clampf(t, 0.001, 1.0))


func _on_bar_started(_bar: int) -> void:
	if _pending_start:
		_pending_start = false
		_stem_player.play()
