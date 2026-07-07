# =============================================================================
#  test_rhythm_math.gd — DATAMINED
#  Headless unit tests for the pure rhythm math the whole game hangs off.
#  Run:  godot --headless -s tests/test_rhythm_math.gd
#  Exits 0 on success, 1 with a message on the first failure.
#
#  Created: 07/07/2026
# =============================================================================
extends SceneTree


var _failures := 0


func _init() -> void:
	_test_ratio_multipliers()
	_test_step_in_beats()
	_test_beat_accuracy()
	_test_time_to_next()
	_test_seconds_per_shot()
	_test_note_for_degree()
	_test_pitch_scale()

	if _failures == 0:
		print("ALL RHYTHM MATH TESTS PASSED")
		quit(0)
	else:
		print("%d TEST(S) FAILED" % _failures)
		quit(1)


func _check(cond: bool, label: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + label)


func _approx(a: float, b: float, eps := 0.001) -> bool:
	return absf(a - b) < eps


func _test_ratio_multipliers() -> void:
	_check(RhythmMath.ratio_multiplier(RhythmMath.BpmRatio.HALF) == 0.5, "ratio HALF")
	_check(RhythmMath.ratio_multiplier(RhythmMath.BpmRatio.UNISON) == 1.0, "ratio UNISON")
	_check(RhythmMath.ratio_multiplier(RhythmMath.BpmRatio.DOUBLE) == 2.0, "ratio DOUBLE")


func _test_step_in_beats() -> void:
	_check(RhythmMath.step_in_beats(RhythmMath.Subdivision.BAR, 4) == 4.0, "step BAR/4")
	_check(RhythmMath.step_in_beats(RhythmMath.Subdivision.BEAT) == 1.0, "step BEAT")
	_check(RhythmMath.step_in_beats(RhythmMath.Subdivision.SIXTEENTH) == 0.25, "step 16th")


func _test_beat_accuracy() -> void:
	# 120 BPM -> beat = 500 ms. Position 4.1 beats = 50 ms late vs beat 4.
	var late := RhythmMath.beat_accuracy_ms(4.1, 120.0, RhythmMath.Subdivision.BEAT)
	_check(_approx(late, 50.0), "accuracy 50ms late, got %f" % late)

	# Position 3.9 beats = 50 ms early vs beat 4.
	var early := RhythmMath.beat_accuracy_ms(3.9, 120.0, RhythmMath.Subdivision.BEAT)
	_check(_approx(early, -50.0), "accuracy 50ms early, got %f" % early)

	# Dead on a 16th.
	var on := RhythmMath.beat_accuracy_ms(2.25, 120.0, RhythmMath.Subdivision.SIXTEENTH)
	_check(_approx(on, 0.0), "accuracy on-16th, got %f" % on)


func _test_time_to_next() -> void:
	# 120 BPM, at beat 4.5 -> next beat in 0.25 s.
	var t := RhythmMath.time_to_next_subdivision(4.5, 120.0, RhythmMath.Subdivision.BEAT)
	_check(_approx(t, 0.25), "time_to_next half-beat, got %f" % t)

	# Exactly on a grid point -> a full step, never 0 (no double-fires).
	var full := RhythmMath.time_to_next_subdivision(4.0, 120.0, RhythmMath.Subdivision.BEAT)
	_check(_approx(full, 0.5), "time_to_next on-grid, got %f" % full)


func _test_seconds_per_shot() -> void:
	# 120 BPM, unison, quarter notes -> 0.5 s per shot.
	var q := RhythmMath.seconds_per_shot(
			120.0, RhythmMath.BpmRatio.UNISON, RhythmMath.Subdivision.BEAT)
	_check(_approx(q, 0.5), "shot interval quarters, got %f" % q)

	# 120 BPM, double-time, 16ths -> 0.0625 s per shot (an SMG playing 32nds
	# against the master grid).
	var fast := RhythmMath.seconds_per_shot(
			120.0, RhythmMath.BpmRatio.DOUBLE, RhythmMath.Subdivision.SIXTEENTH)
	_check(_approx(fast, 0.0625), "shot interval dbl 16ths, got %f" % fast)


func _test_note_for_degree() -> void:
	var scale: Array[int] = [0, 3, 5, 7, 10]  # minor pentatonic
	# F root (5): degree 0 = F, degree 1 = Ab (5+3=8).
	_check(RhythmMath.note_for_degree(5, scale, 0) == 5, "degree 0 root")
	_check(RhythmMath.note_for_degree(5, scale, 1) == 8, "degree 1")
	# Wraps past the scale length (degree 5 -> degree 0 again).
	_check(RhythmMath.note_for_degree(5, scale, 5) == 5, "degree wrap")
	# Key offset transposes chromatically, stays 0-11.
	_check(RhythmMath.note_for_degree(5, scale, 0, 9) == 2, "key offset wrap")


func _test_pitch_scale() -> void:
	_check(_approx(RhythmMath.semitones_to_pitch_scale(0), 1.0), "pitch 0 st")
	_check(_approx(RhythmMath.semitones_to_pitch_scale(12), 2.0), "pitch +12 st")
	_check(_approx(RhythmMath.semitones_to_pitch_scale(7), 1.4983), "pitch +7 st")
