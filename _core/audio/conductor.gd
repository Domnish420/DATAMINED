# =============================================================================
#  conductor.gd — DATAMINED (autoload singleton: `Conductor`)
#  The master rhythm clock. Single source of rhythmic truth for the game.
#
#  Position is derived from the AUDIO clock, not frame time:
#      t = get_playback_position() + get_time_since_last_mix() - output_latency
#  (the documented Godot pattern for sample-accurate sync). Gameplay never
#  reads delta accumulation or Time.* for rhythm — it asks the Conductor.
#
#  Chronoshift note: Engine.time_scale slows _process/physics but NOT the
#  audio mix, so the groove keeps real time while the world crawls — exactly
#  the design intent (see docs/AUDIO_ARCHITECTURE.md §6).
#
#  Created: 07/07/2026
# =============================================================================
extends Node

signal beat(bar: int, beat_in_bar: int)          # every beat
signal bar_started(bar: int)                      # beat 1 of each bar
signal sixteenth(index: int)                      # absolute 16th-note index
signal track_started(track: MusicTrack)

## Player latency calibration, ms. Positive = player hears late.
## Set by the calibration screen; applied in beat_accuracy_ms() only.
var input_latency_offset_ms := 0.0

var track: MusicTrack = null
var playing := false

## Continuous position in beats since song start (fractional). THE value.
var song_position_beats := 0.0
var current_bar := 0            # 0-based
var current_beat_in_bar := 1    # 1-based, like a musician counts

var _player: AudioStreamPlayer
var _last_raw_time := 0.0       # monotonic guard: mix time can report backwards
var _last_whole_beat := -1
var _last_sixteenth := -1
var _freewheel := false         # dev fallback: no audio asset, clock runs on
var _freewheel_time := 0.0      # engine time (explicitly allowed ONLY here)


func _ready() -> void:
	process_priority = -1000  # beat state must be valid before consumers run
	_player = AudioStreamPlayer.new()
	_player.name = "MasterMusicPlayer"
	_player.bus = "Music"
	add_child(_player)


## Start a biome's master track. `stream` inside the MusicTrack is typically an
## AudioStreamSynchronized carrying all backing stems (see audio doc §3).
func play_track(new_track: MusicTrack) -> void:
	track = new_track
	_reset_counters()
	if track.master_stream != null:
		_freewheel = false
		_player.stream = track.master_stream
		_player.play()
	else:
		# Dev-only: no audio authored yet — freewheel a silent clock at the
		# track's BPM so rhythm gameplay is testable without assets.
		_freewheel = true
		_freewheel_time = 0.0
		push_warning("Conductor: track has no stream; freewheeling at %s BPM" % track.bpm)
	playing = true
	track_started.emit(track)


func stop() -> void:
	playing = false
	_player.stop()


func _process(delta: float) -> void:
	if not playing or track == null:
		return

	var t: float
	if _freewheel:
		# Undo Engine.time_scale so chronoshift can't slow the dev clock either.
		_freewheel_time += delta / maxf(Engine.time_scale, 0.001)
		t = _freewheel_time
	else:
		t = (_player.get_playback_position()
				+ AudioServer.get_time_since_last_mix()
				- AudioServer.get_output_latency())
		t = maxf(t, _last_raw_time)  # monotonic: mixes report in chunks
		_last_raw_time = t

	song_position_beats = t * track.bpm / 60.0
	_fire_grid_signals()


# ---- Query API (what gameplay actually calls) --------------------------------

## Signed ms offset from the nearest grid point. Negative = early.
## Latency calibration is applied here and only here.
func beat_accuracy_ms(subdivision: RhythmMath.Subdivision) -> float:
	var calibrated := song_position_beats \
			- input_latency_offset_ms / RhythmMath.beat_duration_ms(track.bpm)
	return RhythmMath.beat_accuracy_ms(
			calibrated, track.bpm, subdivision, track.beats_per_bar)


## True if an input right now lands within +/- window_ms of the grid.
func is_on_beat(subdivision: RhythmMath.Subdivision, window_ms := 90.0) -> bool:
	return absf(beat_accuracy_ms(subdivision)) <= window_ms


## Seconds until the next grid point (for scheduling quantized starts).
func time_to_next(subdivision: RhythmMath.Subdivision) -> float:
	return RhythmMath.time_to_next_subdivision(
			song_position_beats, track.bpm, subdivision, track.beats_per_bar)


func beat_duration() -> float:
	return 60.0 / track.bpm


# ---- Internals ----------------------------------------------------------------

func _fire_grid_signals() -> void:
	var whole_beat := int(floorf(song_position_beats))
	while _last_whole_beat < whole_beat:
		_last_whole_beat += 1
		current_bar = _last_whole_beat / track.beats_per_bar
		current_beat_in_bar = (_last_whole_beat % track.beats_per_bar) + 1
		beat.emit(current_bar, current_beat_in_bar)
		if current_beat_in_bar == 1:
			bar_started.emit(current_bar)

	var six := int(floorf(song_position_beats * 4.0))
	while _last_sixteenth < six:
		_last_sixteenth += 1
		sixteenth.emit(_last_sixteenth)


func _reset_counters() -> void:
	song_position_beats = 0.0
	_last_raw_time = 0.0
	_last_whole_beat = -1
	_last_sixteenth = -1
	current_bar = 0
	current_beat_in_bar = 1
