// ============================================================================
//  WeaponRuntimeProfile.cs — DATAMINED
//  The resolved sum of chassis + parts: final combat stats and final audio
//  identity in one place. Produced by WeaponSO.Resolve(), consumed by
//  WeaponController (combat) and WeaponStemController (audio).
//
//  Created: 06/07/2026
// ============================================================================

using FMODUnity;
using Datamined.Core.Audio;

namespace Datamined.Core.Weapons
{
    public sealed class WeaponRuntimeProfile
    {
        // Identity
        public string         DisplayName;
        public InstrumentRole Role;

        // Combat
        public float Damage;
        public float SpreadDegrees;
        public float ReloadSeconds;
        public int   MagSize;
        public float ProjectileSpeed;
        public int   RicochetBounces;

        // Audio
        public EventReference  StemEvent;
        public BpmRatio        BpmRatio;
        public GridSubdivision FireSubdivision;
        public int             KeyOffsetSemitones;
        public float           FxSendDb;

        /// <summary>
        /// Seconds between shots on this weapon's grid, derived — never authored:
        /// 60 / (masterBPM × ratio × subdivisionsPerBeat).
        /// </summary>
        public float SecondsPerShot(float masterBpm)
        {
            float effectiveBpm = masterBpm * BpmRatio.ToMultiplier();
            float perBeat = FireSubdivision switch
            {
                GridSubdivision.Bar       => 0.25f, // one shot per bar in 4/4
                GridSubdivision.Beat      => 1f,
                GridSubdivision.Eighth    => 2f,
                GridSubdivision.Sixteenth => 4f,
                _                         => 1f,
            };
            return 60f / (effectiveBpm * perBeat);
        }
    }
}
