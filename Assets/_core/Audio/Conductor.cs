// ============================================================================
//  Conductor.cs — DATAMINED
//  The master rhythm clock. Single source of rhythmic truth for the game.
//  Wraps the FMOD master music event: consumes TIMELINE_BEAT / TIMELINE_MARKER
//  callbacks (audio thread), re-publishes them as main-thread C# events, and
//  interpolates song position so any frame can query fractional beat time.
//
//  Created: 06/07/2026
// ============================================================================

using System;
using System.Collections.Concurrent;
using System.Runtime.InteropServices;
using UnityEngine;
using FMODUnity;
using FMOD.Studio;

namespace Datamined.Core.Audio
{
    /// <summary>Grid resolutions gameplay can sync against.</summary>
    public enum GridSubdivision
    {
        Bar       = 0,
        Beat      = 1,  // quarter note in 4/4
        Eighth    = 2,
        Sixteenth = 4,
    }

    [DefaultExecutionOrder(-1000)] // beat state must be valid before consumers update
    public sealed class Conductor : MonoBehaviour
    {
        public static Conductor Instance { get; private set; }

        [SerializeField] private EventReference masterMusicEvent;

        [Tooltip("Player latency calibration, ms. Positive = player hears late. " +
                 "Set by the calibration screen; applied in GetBeatAccuracy only.")]
        [SerializeField] private float inputLatencyOffsetMs = 0f;

        // ---- Public rhythm state (main thread) --------------------------------
        public float  CurrentBpm       { get; private set; } = 120f;
        public int    CurrentBar       { get; private set; }
        public int    CurrentBeat      { get; private set; } // 1-based within bar
        public int    TimeSigUpper     { get; private set; } = 4;
        public float  BeatDuration     => 60f / CurrentBpm;                 // seconds
        public double SongPositionMs   => smoothedPositionMs;
        /// <summary>Continuous position in beats since song start (fractional).</summary>
        public double SongPositionBeats { get; private set; }

        public event Action<int, int> OnBeat;      // (bar, beat)
        public event Action<int>      OnBar;       // (bar)
        public event Action<int>      OnSixteenth; // absolute 16th index
        public event Action<string>   OnMarker;    // named timeline markers

        // ---- Internals ---------------------------------------------------------
        private EventInstance musicInstance;
        private EVENT_CALLBACK beatCallback; // held so the delegate isn't GC'd

        // Written on the FMOD audio thread, drained on the main thread. The
        // callback must not touch Unity APIs or allocate beyond these structs.
        private static readonly ConcurrentQueue<TIMELINE_BEAT_PROPERTIES> beatQueue
            = new ConcurrentQueue<TIMELINE_BEAT_PROPERTIES>();
        private static readonly ConcurrentQueue<string> markerQueue
            = new ConcurrentQueue<string>();

        // Beat anchor from the last TIMELINE_BEAT callback; interpolation base.
        private double lastBeatPositionMs;
        private long   absoluteBeatIndex = -1;
        private double smoothedPositionMs;
        private int    lastSixteenthFired = -1;

        // ---- Lifecycle ---------------------------------------------------------

        private void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
            DontDestroyOnLoad(gameObject);
        }

        private void Start()
        {
            beatCallback  = new EVENT_CALLBACK(TimelineCallback);
            musicInstance = RuntimeManager.CreateInstance(masterMusicEvent);
            musicInstance.setCallback(beatCallback,
                EVENT_CALLBACK_TYPE.TIMELINE_BEAT | EVENT_CALLBACK_TYPE.TIMELINE_MARKER);
            musicInstance.start();
        }

        private void OnDestroy()
        {
            if (Instance != this) return;
            if (musicInstance.isValid())
            {
                musicInstance.setCallback(null);
                musicInstance.stop(FMOD.Studio.STOP_MODE.ALLOWFADEOUT);
                musicInstance.release();
            }
            Instance = null;
        }

        // ---- Per-frame ---------------------------------------------------------

        private void Update()
        {
            DrainCallbackQueues();
            AdvanceSmoothedClock();
            FireSubdivisionEvents();
        }

        private void DrainCallbackQueues()
        {
            while (beatQueue.TryDequeue(out var b))
            {
                CurrentBpm   = b.tempo;
                CurrentBar   = b.bar;
                CurrentBeat  = b.beat;
                TimeSigUpper = b.timesignatureupper;

                absoluteBeatIndex++;
                lastBeatPositionMs = b.position;

                // Snap the smoothed clock if it drifted past tolerance (~10 ms).
                if (Math.Abs(smoothedPositionMs - b.position) > 10.0)
                    smoothedPositionMs = b.position;

                OnBeat?.Invoke(b.bar, b.beat);
                if (b.beat == 1) OnBar?.Invoke(b.bar);
            }

            while (markerQueue.TryDequeue(out var name))
                OnMarker?.Invoke(name);
        }

        private void AdvanceSmoothedClock()
        {
            // Advance on UNSCALED time: Chronoshift slows the game, never the music.
            smoothedPositionMs += Time.unscaledDeltaTime * 1000.0;

            // Gently correct toward FMOD's coarse reported position (updates at
            // mixer-buffer granularity, so it stairsteps — hence the smoothing).
            if (musicInstance.isValid() &&
                musicInstance.getTimelinePosition(out int reportedMs) == FMOD.RESULT.OK)
            {
                double drift = reportedMs - smoothedPositionMs;
                if      (Math.Abs(drift) > 50.0) smoothedPositionMs = reportedMs; // hard snap (seek/loop)
                else if (Math.Abs(drift) >  2.0) smoothedPositionMs += drift * 0.1;
            }

            double beatMs = BeatDuration * 1000.0;
            SongPositionBeats = absoluteBeatIndex
                              + (smoothedPositionMs - lastBeatPositionMs) / beatMs;
        }

        private void FireSubdivisionEvents()
        {
            int sixteenth = (int)Math.Floor(SongPositionBeats * 4.0);
            if (sixteenth > lastSixteenthFired && absoluteBeatIndex >= 0)
            {
                lastSixteenthFired = sixteenth;
                OnSixteenth?.Invoke(sixteenth);
            }
        }

        // ---- Query API (what gameplay actually calls) ---------------------------

        /// <summary>
        /// Signed offset in ms from the nearest grid point of the given subdivision.
        /// Negative = early, positive = late. Latency calibration is applied here
        /// and only here.
        /// </summary>
        public float GetBeatAccuracy(GridSubdivision subdivision)
        {
            double stepBeats = StepInBeats(subdivision);
            double pos       = SongPositionBeats - MsToBeats(inputLatencyOffsetMs);
            double nearest   = Math.Round(pos / stepBeats) * stepBeats;
            return (float)((pos - nearest) * BeatDuration * 1000.0);
        }

        /// <summary>True if an input right now lands within ±windowMs of the grid.</summary>
        public bool IsOnBeat(GridSubdivision subdivision, float windowMs = 90f)
            => Mathf.Abs(GetBeatAccuracy(subdivision)) <= windowMs;

        /// <summary>Seconds (unscaled) until the next grid point of the subdivision.</summary>
        public float TimeToNextSubdivision(GridSubdivision subdivision)
        {
            double stepBeats = StepInBeats(subdivision);
            double next      = Math.Ceiling(SongPositionBeats / stepBeats) * stepBeats;
            return (float)((next - SongPositionBeats) * BeatDuration);
        }

        public void SetLatencyOffset(float ms) => inputLatencyOffsetMs = ms;

        /// <summary>Set a global parameter on the master music event (Intensity, etc.).</summary>
        public void SetMusicParameter(string name, float value)
        {
            if (musicInstance.isValid())
                musicInstance.setParameterByName(name, value);
        }

        private double StepInBeats(GridSubdivision s) => s switch
        {
            GridSubdivision.Bar       => TimeSigUpper,
            GridSubdivision.Beat      => 1.0,
            GridSubdivision.Eighth    => 0.5,
            GridSubdivision.Sixteenth => 0.25,
            _                         => 1.0,
        };

        private double MsToBeats(double ms) => ms / (BeatDuration * 1000.0);

        // ---- FMOD audio-thread callback -----------------------------------------
        // HARD RULES: no Unity API, no managed allocation beyond the marshalled
        // struct/string, no logging. Copy data out and return.

        [AOT.MonoPInvokeCallback(typeof(EVENT_CALLBACK))]
        private static FMOD.RESULT TimelineCallback(
            EVENT_CALLBACK_TYPE type, IntPtr instancePtr, IntPtr parameterPtr)
        {
            switch (type)
            {
                case EVENT_CALLBACK_TYPE.TIMELINE_BEAT:
                {
                    var props = Marshal.PtrToStructure<TIMELINE_BEAT_PROPERTIES>(parameterPtr);
                    beatQueue.Enqueue(props);
                    break;
                }
                case EVENT_CALLBACK_TYPE.TIMELINE_MARKER:
                {
                    var props = Marshal.PtrToStructure<TIMELINE_MARKER_PROPERTIES>(parameterPtr);
                    markerQueue.Enqueue((string)props.name);
                    break;
                }
            }
            return FMOD.RESULT.OK;
        }
    }
}
