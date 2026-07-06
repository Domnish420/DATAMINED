// ============================================================================
//  MusicTrackSO.cs — DATAMINED
//  Per-biome master track metadata: the FMOD event plus the musical key data
//  the ImpactPercussionSystem needs to pitch-quantize ricochets and impacts.
//  Instances live in Assets/_content/Tracks/.
//
//  Created: 06/07/2026
// ============================================================================

using UnityEngine;
using FMODUnity;

namespace Datamined.Core.Audio
{
    [CreateAssetMenu(menuName = "DATAMINED/Music Track", fileName = "Track_")]
    public sealed class MusicTrackSO : ScriptableObject
    {
        [Header("FMOD")]
        public EventReference masterEvent;

        [Header("Musical key (for pitched impacts/ricochets)")]
        [Tooltip("Root note as semitones above C (0=C, 5=F, ...).")]
        [Range(0, 11)] public int rootNote = 5;

        [Tooltip("Scale degrees in semitones from root. Default: minor pentatonic.")]
        public int[] scaleSemitones = { 0, 3, 5, 7, 10 };

        /// <summary>
        /// Nearest in-key chromatic NoteIndex (0-11) for a requested scale degree,
        /// with an optional weapon key offset. Ricochet chains pass bounce index
        /// as the degree to arpeggiate up the scale.
        /// </summary>
        public int NoteForDegree(int degree, int keyOffsetSemitones = 0)
        {
            int step = scaleSemitones[Mathf.Abs(degree) % scaleSemitones.Length];
            return (rootNote + step + keyOffsetSemitones + 120) % 12;
        }
    }
}
