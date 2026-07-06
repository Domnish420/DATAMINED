// ============================================================================
//  WeaponPartSO.cs — DATAMINED
//  One attachable weapon part. A part carries BOTH a combat StatBlock and an
//  AudioProfile — the same asset drives stats and sound, so they can never
//  desync. Instances live in Assets/_content/Parts/.
//
//  Created: 06/07/2026
// ============================================================================

using UnityEngine;
using FMODUnity;
using Datamined.Core.Audio;

namespace Datamined.Core.Weapons
{
    public enum PartSlot { Chassis, Barrel, Magazine, Core, Firmware }

    /// <summary>Which layer of the mix this weapon occupies.</summary>
    public enum InstrumentRole { Kick, Snare, Hat, Bass, Lead, Stab }

    /// <summary>
    /// Weapon tempo is ALWAYS a locked ratio of the master track BPM (GDD §7.2).
    /// This is what keeps a three-weapon loadout polyrhythmic instead of noisy.
    /// </summary>
    public enum BpmRatio { Half, ThreeQuarter, Unison, OneAndHalf, Double }

    public static class BpmRatioExtensions
    {
        public static float ToMultiplier(this BpmRatio r) => r switch
        {
            BpmRatio.Half         => 0.5f,
            BpmRatio.ThreeQuarter => 0.75f,
            BpmRatio.Unison       => 1.0f,
            BpmRatio.OneAndHalf   => 1.5f,
            BpmRatio.Double       => 2.0f,
            _                     => 1.0f,
        };
    }

    /// <summary>Multiplicative/additive combat modifiers a part contributes.</summary>
    [System.Serializable]
    public struct StatBlock
    {
        [Header("Multipliers (1 = no change)")]
        public float damageMult;
        public float spreadMult;
        public float reloadTimeMult;
        public float projectileSpeedMult;

        [Header("Additive")]
        public int magSizeDelta;
        public int ricochetBouncesDelta;

        public static StatBlock Identity => new StatBlock
        {
            damageMult = 1f, spreadMult = 1f, reloadTimeMult = 1f,
            projectileSpeedMult = 1f, magSizeDelta = 0, ricochetBouncesDelta = 0,
        };
    }

    /// <summary>Everything a part contributes to the weapon's sound.</summary>
    [System.Serializable]
    public struct AudioProfile
    {
        [Tooltip("Optional stem override. Empty = keep the chassis stem. " +
                 "Typically only Chassis parts set this.")]
        public EventReference stemOverride;

        [Tooltip("Fire-grid tempo relative to master BPM. Magazines own this.")]
        public BpmRatio bpmRatio;

        [Tooltip("Subdivision the weapon fires on within its ratio'd grid.")]
        public GridSubdivision fireSubdivision;

        [Tooltip("Semitone offset applied to impact/ricochet notes. Cores own this.")]
        [Range(-12, 12)] public int keyOffsetSemitones;

        [Tooltip("Send level (dB) into the shared FX return (delay/verb). " +
                 "Firmware parts own this. 0 = unity, -80 = off.")]
        [Range(-80f, 10f)] public float fxSendDb;
    }

    [CreateAssetMenu(menuName = "DATAMINED/Weapon Part", fileName = "Part_")]
    public sealed class WeaponPartSO : ScriptableObject
    {
        public string displayName;
        public PartSlot slot;
        [TextArea] public string flavourText;

        [Header("Combat")]
        public StatBlock stats = StatBlock.Identity;

        [Header("Audio")]
        public AudioProfile audio;

        [Tooltip("Which audio fields this part actually overrides on the weapon. " +
                 "E.g. a Magazine sets Ratio+Subdivision, a Core sets KeyOffset.")]
        public AudioOverrideFlags audioOverrides;
    }

    [System.Flags]
    public enum AudioOverrideFlags
    {
        None            = 0,
        Stem            = 1 << 0,
        RatioAndGrid    = 1 << 1,
        KeyOffset       = 1 << 2,
        FxSend          = 1 << 3,
    }
}
