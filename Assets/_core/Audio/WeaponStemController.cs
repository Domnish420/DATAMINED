// ============================================================================
//  WeaponStemController.cs — DATAMINED
//  Owns the FMOD stem EventInstance for one equipped weapon. Starts the stem
//  quantized to the bar, gates fire timing against the Conductor, and triggers
//  the on-beat musical accent for Sync Shots. One instance per weapon slot.
//
//  Created: 06/07/2026
// ============================================================================

using UnityEngine;
using FMODUnity;
using FMOD.Studio;
using Datamined.Core.Weapons;

namespace Datamined.Core.Audio
{
    public sealed class WeaponStemController : MonoBehaviour
    {
        [Tooltip("Sync Shot timing window, ms either side of the grid point. " +
                 "Difficulty/assist settings scale this.")]
        [SerializeField] private float syncWindowMs = 90f;

        private WeaponRuntimeProfile profile;
        private EventInstance stemInstance;
        private PARAMETER_ID accentParamId;   // cached: zero per-shot allocations
        private PARAMETER_ID activityParamId;

        /// <summary>Call on weapon equip / after any part swap.</summary>
        public void Bind(WeaponRuntimeProfile newProfile)
        {
            Unbind();
            profile = newProfile;

            stemInstance = RuntimeManager.CreateInstance(profile.StemEvent);
            CacheParam("Accent",   out accentParamId);
            CacheParam("Activity", out activityParamId);

            // The stem event's instrument is authored with 1-bar quantization in
            // FMOD Studio, so this start lands on the next bar automatically.
            stemInstance.start();
        }

        public void Unbind()
        {
            if (!stemInstance.isValid()) return;
            stemInstance.stop(FMOD.Studio.STOP_MODE.ALLOWFADEOUT);
            stemInstance.release();
        }

        /// <summary>
        /// Called by WeaponController on trigger pull. Returns the shot verdict;
        /// the gunshot transient always plays immediately elsewhere — only the
        /// MUSICAL layer is quantized (split-layer trick, audio doc §4).
        /// </summary>
        public ShotVerdict TryFire()
        {
            var conductor = Conductor.Instance;
            float offsetMs = conductor.GetBeatAccuracy(profile.FireSubdivision);

            if (Mathf.Abs(offsetMs) <= syncWindowMs)
            {
                // Sync Shot: fire the stem's accent (authored as a quantized
                // instrument in FMOD, so it snaps to the grid even if we're
                // a few ms early/late).
                stemInstance.setParameterByID(accentParamId, 1f);
                return new ShotVerdict { IsSync = true, OffsetMs = offsetMs };
            }

            return new ShotVerdict { IsSync = false, OffsetMs = offsetMs };
        }

        /// <summary>0..1 recent-fire activity; the stem event uses it to fade
        /// its loop in/out so idle weapons drop out of the mix.</summary>
        public void SetActivity(float t)
        {
            if (stemInstance.isValid())
                stemInstance.setParameterByID(activityParamId, t);
        }

        private void CacheParam(string name, out PARAMETER_ID id)
        {
            id = default;
            if (stemInstance.getDescription(out EventDescription desc) == FMOD.RESULT.OK &&
                desc.getParameterDescriptionByName(name, out PARAMETER_DESCRIPTION pd) == FMOD.RESULT.OK)
            {
                id = pd.id;
            }
        }

        private void OnDestroy() => Unbind();
    }

    public struct ShotVerdict
    {
        public bool  IsSync;
        public float OffsetMs; // signed: negative = early
    }
}
