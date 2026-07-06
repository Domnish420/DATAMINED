// ============================================================================
//  WeaponSO.cs — DATAMINED
//  A weapon chassis: base combat stats, base musical identity, and the part
//  loadout. Resolve() folds chassis + parts into a WeaponRuntimeProfile — the
//  single struct combat AND audio systems read from. Instances live in
//  Assets/_content/Weapons/.
//
//  Created: 06/07/2026
// ============================================================================

using System.Collections.Generic;
using UnityEngine;
using FMODUnity;
using Datamined.Core.Audio;

namespace Datamined.Core.Weapons
{
    [CreateAssetMenu(menuName = "DATAMINED/Weapon", fileName = "Weapon_")]
    public sealed class WeaponSO : ScriptableObject
    {
        [Header("Identity")]
        public string displayName;
        public InstrumentRole role;

        [Header("Base combat stats")]
        public float baseDamage        = 10f;
        public float baseSpreadDegrees = 2f;
        public float baseReloadSeconds = 1.5f;
        public int   baseMagSize       = 12;
        public float projectileSpeed   = 90f;

        [Header("Base audio")]
        [Tooltip("Looping stem event, authored at master tempo, 1-2 bars.")]
        public EventReference baseStem;
        public BpmRatio        baseBpmRatio        = BpmRatio.Unison;
        public GridSubdivision baseFireSubdivision = GridSubdivision.Beat;

        [Header("Loadout (one part per slot; Chassis slot unused here)")]
        public List<WeaponPartSO> equippedParts = new List<WeaponPartSO>();

        /// <summary>
        /// Fold chassis + parts into the final profile. Called on equip and on
        /// every part swap; the result is cached by the owner, never per-frame.
        /// </summary>
        public WeaponRuntimeProfile Resolve()
        {
            var p = new WeaponRuntimeProfile
            {
                DisplayName        = displayName,
                Role               = role,
                Damage             = baseDamage,
                SpreadDegrees      = baseSpreadDegrees,
                ReloadSeconds      = baseReloadSeconds,
                MagSize            = baseMagSize,
                ProjectileSpeed    = projectileSpeed,
                RicochetBounces    = 0,
                StemEvent          = baseStem,
                BpmRatio           = baseBpmRatio,
                FireSubdivision    = baseFireSubdivision,
                KeyOffsetSemitones = 0,
                FxSendDb           = -80f,
            };

            foreach (var part in equippedParts)
            {
                if (part == null) continue;

                // Combat: multipliers compose, deltas add.
                p.Damage          *= part.stats.damageMult;
                p.SpreadDegrees   *= part.stats.spreadMult;
                p.ReloadSeconds   *= part.stats.reloadTimeMult;
                p.ProjectileSpeed *= part.stats.projectileSpeedMult;
                p.MagSize         += part.stats.magSizeDelta;
                p.RicochetBounces += part.stats.ricochetBouncesDelta;

                // Audio: parts only touch the fields they declare ownership of.
                var f = part.audioOverrides;
                if ((f & AudioOverrideFlags.Stem) != 0 && !part.audio.stemOverride.IsNull)
                    p.StemEvent = part.audio.stemOverride;
                if ((f & AudioOverrideFlags.RatioAndGrid) != 0)
                {
                    p.BpmRatio        = part.audio.bpmRatio;
                    p.FireSubdivision = part.audio.fireSubdivision;
                }
                if ((f & AudioOverrideFlags.KeyOffset) != 0)
                    p.KeyOffsetSemitones += part.audio.keyOffsetSemitones;
                if ((f & AudioOverrideFlags.FxSend) != 0)
                    p.FxSendDb = Mathf.Max(p.FxSendDb, part.audio.fxSendDb);
            }

            p.MagSize = Mathf.Max(1, p.MagSize);
            return p;
        }
    }
}
