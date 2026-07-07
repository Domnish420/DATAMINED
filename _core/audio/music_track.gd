# =============================================================================
#  music_track.gd — DATAMINED
#  Per-biome master track metadata: the stream (typically AudioStreamSynchronized
#  carrying all backing stems), tempo, and the musical key data the impact/
#  ricochet system needs to pitch-quantize hits. Instances live in
#  res://_content/tracks/.
#
#  Created: 07/07/2026
# =============================================================================
class_name MusicTrack
extends Resource


@export_group("Playback")
## AudioStreamSynchronized with one sub-stream per backing stem
## (drums / bass / keys / lead), all authored at the same tempo.
@export var master_stream: AudioStream

@export_group("Tempo")
@export_range(60.0, 200.0) var bpm := 122.0
@export_range(2, 7) var beats_per_bar := 4

@export_group("Key (for pitched impacts/ricochets)")
## Root note as semitones above C (0=C, 5=F, ...).
@export_range(0, 11) var root_note := 5
## Scale degrees in semitones from root. Default: minor pentatonic.
@export var scale_semitones: Array[int] = [0, 3, 5, 7, 10]

@export_group("Stem layer names (index = AudioStreamSynchronized sub-stream)")
## Hashrate tiers unmute these in order (see HashrateSystem).
@export var stem_names: Array[String] = ["drums", "bass", "keys", "lead"]


## Nearest in-key chromatic note (0-11) for a scale degree + weapon key offset.
func note_for_degree(degree: int, key_offset_semitones := 0) -> int:
	return RhythmMath.note_for_degree(
			root_note, scale_semitones, degree, key_offset_semitones)
