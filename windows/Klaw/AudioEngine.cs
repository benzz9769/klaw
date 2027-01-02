using NAudio.CoreAudioApi;
using NAudio.Wave;
using NAudio.Wave.SampleProviders;

namespace Klaw;

public enum KeyKind { Letter, Space, Enter, Backspace, Modifier, Punct }
public enum KeyAction { Press, Release }
public enum MouseKind { Left, Right, Other, WheelUp, WheelDown }

/// <summary>
/// Real-time software mixer replacing the macOS AVAudioEngine graph:
/// keyboard bus → 2-band shelf EQ (tone) → master, mouse bus (separate volume) → master,
/// ambience loop with fades → master. Output goes to WASAPI shared mode (WaveOut fallback).
/// </summary>
public sealed class KlawMixer : ISampleProvider
{
    public const int Rate = AudioEngine.SampleRate;
    public WaveFormat WaveFormat { get; } = WaveFormat.CreateIeeeFloatWaveFormat(Rate, 2);

    private sealed class Voice
    {
        public float[] Data = Array.Empty<float>();
        public int Pos;
        public float Gain;
    }

    private readonly object gate = new();
    private readonly List<Voice> kb = new();
    private readonly List<Voice> mouse = new();
    private const int MaxKeyboardVoices = 16;
    private const int MaxMouseVoices = 8;
    private float kbGain = 1f, mouseGain = 1f;

    // Ambience (stereo interleaved, own volume + linear fades).
    private float[]? amb;
    private int ambPos;
    private bool ambPlaying;
    private float ambGain, ambTarget, ambStep;

    // Tone EQ: low shelf 160 Hz (gain -tone*4.5 dB) + high shelf 3200 Hz (+tone*4.5 dB).
    private bool eqActive;
    private double lB0 = 1, lB1, lB2, lA1, lA2;
    private double hB0 = 1, hB1, hB2, hA1, hA2;
    private double lz1L, lz2L, lz1R, lz2R, hz1L, hz2L, hz1R, hz2R;

    public void SetBusGains(float keyboard, float mouse)
    {
        lock (gate) { kbGain = Math.Clamp(keyboard, 0f, 1f); mouseGain = Math.Clamp(mouse, 0f, 1f); }
    }

    public void SetTone(double tone)
    {
        double t = Math.Clamp(tone, -1.0, 1.0);
        lock (gate)
        {
            if (Math.Abs(t) < 0.0005)
            {
                eqActive = false;
                lB0 = hB0 = 1; lB1 = lB2 = lA1 = lA2 = 0; hB1 = hB2 = hA1 = hA2 = 0;
                lz1L = lz2L = lz1R = lz2R = hz1L = hz2L = hz1R = hz2R = 0;
                return;
            }
            ComputeShelf(lowShelf: true, 160.0, -t * 4.5, out lB0, out lB1, out lB2, out lA1, out lA2);
            ComputeShelf(lowShelf: false, 3200.0, t * 4.5, out hB0, out hB1, out hB2, out hA1, out hA2);
            eqActive = true;
        }
    }

    private static void ComputeShelf(bool lowShelf, double freq, double gainDb, out double b0, out double b1, out double b2, out double a1, out double a2)
    {
        double A = Math.Pow(10.0, gainDb / 40.0);
        double w0 = 2.0 * Math.PI * freq / Rate;
        double cos = Math.Cos(w0), sin = Math.Sin(w0);
        const double S = 0.8; // shelf slope
        double alpha = sin / 2.0 * Math.Sqrt((A + 1.0 / A) * (1.0 / S - 1.0) + 2.0);
        double twoSqrtAAlpha = 2.0 * Math.Sqrt(A) * alpha;
        double a0;
        if (lowShelf)
        {
            b0 = A * ((A + 1) - (A - 1) * cos + twoSqrtAAlpha);
            b1 = 2 * A * ((A - 1) - (A + 1) * cos);
            b2 = A * ((A + 1) - (A - 1) * cos - twoSqrtAAlpha);
            a0 = (A + 1) + (A - 1) * cos + twoSqrtAAlpha;
            a1 = -2 * ((A - 1) + (A + 1) * cos);
            a2 = (A + 1) + (A - 1) * cos - twoSqrtAAlpha;
        }
        else
        {
            b0 = A * ((A + 1) + (A - 1) * cos + twoSqrtAAlpha);
            b1 = -2 * A * ((A - 1) + (A + 1) * cos);
            b2 = A * ((A + 1) + (A - 1) * cos - twoSqrtAAlpha);
            a0 = (A + 1) - (A - 1) * cos + twoSqrtAAlpha;
            a1 = 2 * ((A - 1) - (A + 1) * cos);
            a2 = (A + 1) - (A - 1) * cos - twoSqrtAAlpha;
        }
        b0 /= a0; b1 /= a0; b2 /= a0; a1 /= a0; a2 /= a0;
    }

    public void PushKeyboard(float[] data, float gain)
    {
        lock (gate)
        {
            if (kb.Count >= MaxKeyboardVoices) kb.RemoveAt(0);
            kb.Add(new Voice { Data = data, Pos = 0, Gain = Math.Clamp(gain, 0f, 1f) });
        }
    }

    public void PushMouse(float[] data, float gain)
    {
        lock (gate)
        {
            if (mouse.Count >= MaxMouseVoices) mouse.RemoveAt(0);
            mouse.Add(new Voice { Data = data, Pos = 0, Gain = Math.Clamp(gain, 0f, 1f) });
        }
    }

    /// <summary>(Re)loads the ambience loop. Starts playing at gain 0 when autoPlay is true.</summary>
    public void AmbienceLoad(float[] data, bool autoPlay, float target)
    {
        lock (gate)
        {
            amb = data;
            ambPos = 0;
            ambGain = 0f;
            ambTarget = autoPlay ? Math.Clamp(target, 0f, 1f) : 0f;
            ambPlaying = autoPlay && ambTarget > 0f;
            ambStep = ambPlaying ? ambTarget / (0.45f * Rate) : 0f;
        }
    }

    /// <summary>Fades ambience toward target over the given duration. Gain 0 stops the loop once reached.</summary>
    public void AmbienceFadeTo(float target, double seconds)
    {
        lock (gate)
        {
            if (amb == null) return;
            target = Math.Clamp(target, 0f, 1f);
            if (target > 0f && !ambPlaying)
            {
                ambPlaying = true;
                ambPos = 0;
                ambGain = 0f;
            }
            ambTarget = target;
            float dist = Math.Abs(target - ambGain);
            ambStep = seconds > 0.001 ? (float)(dist / (seconds * Rate)) : dist + 1f;
        }
    }

    public void AmbienceStop()
    {
        lock (gate)
        {
            amb = null;
            ambPlaying = false;
            ambGain = 0f;
            ambTarget = 0f;
            ambStep = 0f;
        }
    }

    public void SilenceAll()
    {
        lock (gate)
        {
            kb.Clear();
            mouse.Clear();
        }
    }

    public int Read(float[] buffer, int offset, int count)
    {
        lock (gate)
        {
            bool any = kb.Count > 0 || mouse.Count > 0 || (ambPlaying && amb != null);
            if (!any)
            {
                Array.Clear(buffer, offset, count);
                return count;
            }
            if ((count & 1) == 1) buffer[offset + count - 1] = 0f;

            int frames = count / 2;
            for (int f = 0; f < frames; f++)
            {
                double kl = 0, kr = 0;
                for (int i = kb.Count - 1; i >= 0; i--)
                {
                    var v = kb[i];
                    if (v.Pos < v.Data.Length)
                    {
                        float s = v.Data[v.Pos++] * v.Gain;
                        kl += s;
                        kr += s;
                    }
                    if (v.Pos >= v.Data.Length) kb.RemoveAt(i);
                }
                double dl = 0, dr = 0;
                for (int i = mouse.Count - 1; i >= 0; i--)
                {
                    var v = mouse[i];
                    if (v.Pos < v.Data.Length)
                    {
                        float s = v.Data[v.Pos++] * v.Gain;
                        dl += s;
                        dr += s;
                    }
                    if (v.Pos >= v.Data.Length) mouse.RemoveAt(i);
                }
                if (ambPlaying && amb != null)
                {
                    if (ambPos + 1 < amb.Length)
                    {
                        dl += amb[ambPos] * ambGain;
                        dr += amb[ambPos + 1] * ambGain;
                        ambPos += 2;
                        if (ambPos + 1 >= amb.Length) ambPos = 0;
                    }
                    else ambPos = 0;
                    if (ambGain < ambTarget) ambGain = Math.Min(ambTarget, ambGain + ambStep);
                    else if (ambGain > ambTarget) ambGain = Math.Max(ambTarget, ambGain - ambStep);
                    if (ambTarget <= 0f && ambGain <= 0.00001f) { ambGain = 0f; ambPlaying = false; }
                }

                kl *= kbGain;
                kr *= kbGain;
                double oL, oR;
                if (eqActive)
                {
                    // Low shelf
                    double y = lB0 * kl + lz1L; lz1L = lB1 * kl - lA1 * y + lz2L; lz2L = lB2 * kl - lA2 * y;
                    double y2 = hB0 * y + hz1L; hz1L = hB1 * y - hA1 * y2 + hz2L; hz2L = hB2 * y - hA2 * y2;
                    oL = y2;
                    y = lB0 * kr + lz1R; lz1R = lB1 * kr - lA1 * y + lz2R; lz2R = lB2 * kr - lA2 * y;
                    y2 = hB0 * y + hz1R; hz1R = hB1 * y - hA1 * y2 + hz2R; hz2R = hB2 * y - hA2 * y2;
                    oR = y2;
                }
                else { oL = kl; oR = kr; }

                dl *= mouseGain;
                dr *= mouseGain;
                int idx = offset + f * 2;
                buffer[idx] = (float)Math.Clamp(oL + dl, -1.0, 1.0);
                buffer[idx + 1] = (float)Math.Clamp(oR + dr, -1.0, 1.0);
            }
            return count;
        }
    }
}

/// <summary>Windows counterpart of SoundEngine in Sources/main.swift.</summary>
public sealed class AudioEngine : IDisposable
{
    public const int SampleRate = 48000;

    private readonly AppSettings s;
    private readonly string soundsDir;
    private readonly KlawMixer mixer = new();
    private readonly object outputLock = new();
    private IWavePlayer? output;
    private readonly System.Threading.Timer watchdog;
    private bool disposed;

    // Volatile settings read from hook / audio / timer threads.
    private volatile int selectedPackId;
    private volatile int selectedMousePackId;
    private volatile bool globalListenEnabled, playRepeatOnHold, playSpecialKeys, playReleaseSounds, mouseSoundEnabled;
    private volatile bool autoQuietInCalls, muted, callActive;
    private volatile int totalKeyCount, totalMouseCount, currentPackKeyCount;
    private volatile int loadToken, mouseLoadToken;

    // Current buffers (reference swap after background decode).
    private volatile Dictionary<string, List<float[]>> buffers = new(StringComparer.Ordinal);
    private volatile Dictionary<string, List<float[]>> ranadBuffers = new(StringComparer.Ordinal);
    private volatile Dictionary<string, List<float[]>> mouseBuffers = new(StringComparer.Ordinal);
    private int letterPressCursor, letterReleaseCursor;
    private readonly Dictionary<string, int> mouseCursors = new(StringComparer.Ordinal);
    private string lastMouseKey = string.Empty;
    private long lastMouseClickTicks, lastWheelTicks;
    private readonly object cursorGate = new();

    private readonly Dictionary<string, float[]> ambienceCache = new(StringComparer.Ordinal);
    private string ambienceLoadedScene = "none";

    public PackDef[] PacksList => Packs.All;
    public bool GlobalListenEnabled => globalListenEnabled;
    public bool PlayRepeatOnHold => playRepeatOnHold;
    public bool PlaySpecialKeys => playSpecialKeys;
    public bool PlayReleaseSounds => playReleaseSounds;
    public bool MouseSoundEnabled => mouseSoundEnabled;
    public bool AutoQuietInCalls => autoQuietInCalls;
    public bool Muted => muted;
    public bool CallActive => callActive;
    public bool IsQuiet => muted || (autoQuietInCalls && callActive);
    public string SelectedPackId => PackIdAt(selectedPackId);
    public string SelectedMousePackId => MouseIdAt(selectedMousePackId);
    public double Volume { get; private set; }
    public double MouseVolume { get; private set; }
    public double Tone { get; private set; }
    public double EffectLevel { get; private set; }
    public double AmbienceVolume { get; private set; }
    public string AmbienceScene { get; private set; }
    public int TotalKeyCount => totalKeyCount;
    public int TotalMouseCount => totalMouseCount;
    public int CurrentPackKeyCount => currentPackKeyCount;

    // Index-based storage so volatile reads are cheap and safe.
    private static readonly string[] MainIndex = Packs.MainIds.OrderBy(x => x, StringComparer.Ordinal).ToArray();
    private static readonly string[] MouseIndex = Packs.MouseIds.OrderBy(x => x, StringComparer.Ordinal).ToArray();
    private string PackIdAt(int index) => index >= 0 && index < MainIndex.Length ? MainIndex[index] : "creamy_thock";
    private string MouseIdAt(int index) => index >= 0 && index < MouseIndex.Length ? MouseIndex[index] : "kumo_click";
    private static int MainIndexOf(string id) { int i = Array.IndexOf(MainIndex, id); return i >= 0 ? i : Array.IndexOf(MainIndex, "creamy_thock"); }
    private static int MouseIndexOf(string id) { int i = Array.IndexOf(MouseIndex, id); return i >= 0 ? i : Array.IndexOf(MouseIndex, "kumo_click"); }

    public event Action<string, string, string>? OnPulse; // label, kind, action
    public event Action? OnStateChange;

    public AudioEngine(AppSettings settings, string resourcesDir)
    {
        s = settings;
        soundsDir = Path.Combine(resourcesDir, "Sounds");
        selectedPackId = MainIndexOf(settings.SelectedPackId);
        selectedMousePackId = MouseIndexOf(settings.SelectedMousePackId);
        Volume = Math.Clamp(settings.Volume, 0, 1);
        MouseVolume = Math.Clamp(settings.MouseVolume, 0, 1);
        Tone = Math.Clamp(settings.Tone, -1, 1);
        EffectLevel = Math.Clamp(settings.EffectLevel, 0, 1);
        AmbienceVolume = Math.Clamp(settings.AmbienceVolume, 0, 1);
        AmbienceScene = settings.AmbienceScene is "rain" or "stream" or "wind" ? settings.AmbienceScene : "none";
        globalListenEnabled = settings.GlobalListenEnabled;
        playRepeatOnHold = settings.PlayRepeatOnHold;
        playSpecialKeys = settings.PlaySpecialKeys;
        playReleaseSounds = settings.PlayReleaseSounds;
        mouseSoundEnabled = settings.MouseSoundEnabled;
        autoQuietInCalls = settings.AutoQuietInCalls;
        muted = settings.Muted;

        mixer.SetBusGains((float)Volume, (float)MouseVolume);
        mixer.SetTone(Tone);

        StartOutput();
        watchdog = new System.Threading.Timer(_ => WatchdogTick(), null, 2500, 2500);

        LoadPack(settings.SelectedPackId, previewAfterLoad: false);
        LoadMousePack(settings.SelectedMousePackId, previewAfterLoad: false);
        SyncAmbience(initial: true);
    }

    // ---------------------------------------------------------------- output

    private void StartOutput()
    {
        if (disposed) return;
        lock (outputLock)
        {
            try { output?.Stop(); } catch { }
            try { output?.Dispose(); } catch { }
            output = null;
            IWavePlayer? created = null;
            try
            {
                var wasapi = new WasapiOut(AudioClientShareMode.Shared, true, 45);
                wasapi.Init(mixer);
                created = wasapi;
            }
            catch
            {
                try { created?.Dispose(); } catch { }
                created = null;
                try
                {
                    var wave = new WaveOutEvent { DesiredLatency = 60, NumberOfBuffers = 3 };
                    wave.Init(mixer);
                    created = wave;
                }
                catch { created = null; }
            }
            if (created != null)
            {
                try { created.Play(); output = created; }
                catch { try { created.Dispose(); } catch { } output = null; }
            }
        }
    }

    private void WatchdogTick()
    {
        if (disposed) return;
        bool needsRestart;
        lock (outputLock) needsRestart = output == null || output.PlaybackState != PlaybackState.Playing;
        if (needsRestart) StartOutput();
    }

    // ---------------------------------------------------------------- settings

    public void SetVolume(double v)
    {
        Volume = Math.Clamp(v, 0, 1);
        s.Volume = Volume;
        mixer.SetBusGains((float)Volume, (float)MouseVolume);
    }

    public void SetMouseVolume(double v)
    {
        MouseVolume = Math.Clamp(v, 0, 1);
        s.MouseVolume = MouseVolume;
        mixer.SetBusGains((float)Volume, (float)MouseVolume);
    }

    public void SetTone(double t)
    {
        Tone = Math.Clamp(t, -1, 1);
        s.Tone = Tone;
        mixer.SetTone(Tone);
    }

    public void SetEffectLevel(double v) { EffectLevel = Math.Clamp(v, 0, 1); s.EffectLevel = EffectLevel; }
    public void SetGlobalListen(bool v) { globalListenEnabled = v; s.GlobalListenEnabled = v; }
    public void SetPlayRepeat(bool v) { playRepeatOnHold = v; s.PlayRepeatOnHold = v; }
    public void SetPlaySpecial(bool v) { playSpecialKeys = v; s.PlaySpecialKeys = v; }
    public void SetPlayRelease(bool v) { playReleaseSounds = v; s.PlayReleaseSounds = v; }
    public void SetMouseEnabled(bool v) { mouseSoundEnabled = v; s.MouseSoundEnabled = v; }

    public void SetAutoQuiet(bool v)
    {
        autoQuietInCalls = v;
        s.AutoQuietInCalls = v;
        if (!v) callActive = false;
        SyncAmbience();
    }

    public void SetMuted(bool v)
    {
        muted = v;
        s.Muted = v;
        SyncAmbience();
    }

    public void SetCallActive(bool v)
    {
        if (callActive == v) return;
        callActive = v;
        SyncAmbience();
    }

    public void SetAmbienceScene(string scene)
    {
        if (scene != "rain" && scene != "stream" && scene != "wind" && scene != "none") return;
        AmbienceScene = scene;
        s.AmbienceScene = scene;
        SyncAmbience();
    }

    public void SetAmbienceVolume(double v)
    {
        AmbienceVolume = Math.Clamp(v, 0, 1);
        s.AmbienceVolume = AmbienceVolume;
        SyncAmbience();
    }

    // ---------------------------------------------------------------- ambience

    private void SyncAmbience(bool initial = false)
    {
        string scene = AmbienceScene;
        if (scene == "none" || scene == "off")
        {
            mixer.AmbienceStop();
            ambienceLoadedScene = "none";
            return;
        }
        bool quiet = IsQuiet;
        float target = quiet || AmbienceVolume <= 0.001 ? 0f : (float)Math.Clamp(AmbienceVolume, 0, 1);
        if (ambienceLoadedScene != scene)
        {
            if (!ambienceCache.TryGetValue(scene, out var data) || data == null)
            {
                data = LoadStereoFile(Path.Combine(soundsDir, "ambience", scene + ".wav"));
                if (data == null) { mixer.AmbienceStop(); ambienceLoadedScene = "none"; return; }
                ambienceCache[scene] = data;
            }
            ambienceLoadedScene = scene;
            mixer.AmbienceLoad(data, autoPlay: target > 0f, target: target);
        }
        else
        {
            mixer.AmbienceFadeTo(target, target <= 0f ? 0.25 : (quiet ? 0.25 : 0.3));
        }
    }

    // ---------------------------------------------------------------- packs

    public static string SoundsBaseDir(string resourcesDir) => Path.Combine(resourcesDir, "Sounds");

    /// <summary>Decodes all WAVs in a voice folder into mono 48 kHz float buffers, grouped by key like the macOS app.</summary>
    public static (Dictionary<string, List<float[]>> Buffers, int Count) DecodeFolder(string baseDir)
    {
        var result = new Dictionary<string, List<float[]>>(StringComparer.Ordinal);
        if (!Directory.Exists(baseDir)) return (result, 0);
        var files = Directory.GetFiles(baseDir);
        var groups = new Dictionary<string, List<string>>(StringComparer.Ordinal);
        foreach (var url in files)
        {
            string ext = Path.GetExtension(url).ToLowerInvariant();
            if (ext != ".wav" && ext != ".caf" && ext != ".m4a") continue;
            string name = Path.GetFileNameWithoutExtension(url);
            string key = name;
            int us = name.LastIndexOf('_');
            if (us > 0 && us < name.Length - 1 && int.TryParse(name.AsSpan(us + 1), out _))
                key = name[..us];
            if (!groups.TryGetValue(key, out var list)) groups[key] = list = new List<string>();
            list.Add(url);
        }
        int count = 0;
        foreach (var kv in groups)
        {
            var sorted = kv.Value.OrderBy(u => Path.GetFileName(u), StringComparer.Ordinal).ToList();
            var arr = new List<float[]>();
            foreach (var u in sorted)
            {
                var pcm = LoadMonoFile(u);
                if (pcm != null && pcm.Length > 0) { arr.Add(pcm); count++; }
            }
            if (arr.Count > 0) result[kv.Key] = arr;
        }
        return (result, count);
    }

    /// <summary>Decodes any NAudio-readable file into mono float samples at 48 kHz.</summary>
    public static float[]? LoadMonoFile(string path)
    {
        try
        {
            if (!File.Exists(path)) return null;
            using var reader = new AudioFileReader(path);
            ISampleProvider sp = reader;
            int ch = sp.WaveFormat.Channels;
            if (ch == 2) sp = new StereoToMonoSampleProvider(sp) { LeftVolume = 0.5f, RightVolume = 0.5f };
            else if (ch != 1) return null;
            if (sp.WaveFormat.SampleRate != SampleRate) sp = new WdlResamplingSampleProvider(sp, SampleRate);
            var samples = new List<float>(SampleRate / 2);
            var tmp = new float[8192];
            int n;
            while ((n = sp.Read(tmp, 0, tmp.Length)) > 0)
            {
                for (int i = 0; i < n; i++) samples.Add(tmp[i]);
            }
            return samples.ToArray();
        }
        catch { return null; }
    }

    /// <summary>Decodes an ambience track into interleaved stereo float samples at 48 kHz.</summary>
    public static float[]? LoadStereoFile(string path)
    {
        try
        {
            if (!File.Exists(path)) return null;
            using var reader = new AudioFileReader(path);
            ISampleProvider sp = reader;
            int ch = sp.WaveFormat.Channels;
            if (sp.WaveFormat.SampleRate != SampleRate) sp = new WdlResamplingSampleProvider(sp, SampleRate);
            var all = new List<float>(SampleRate);
            var tmp = new float[8192];
            int n;
            if (ch == 1)
            {
                while ((n = sp.Read(tmp, 0, tmp.Length)) > 0)
                    for (int i = 0; i < n; i++) { all.Add(tmp[i]); all.Add(tmp[i]); }
            }
            else if (ch == 2)
            {
                while ((n = sp.Read(tmp, 0, tmp.Length)) > 0)
                    for (int i = 0; i < n; i++) all.Add(tmp[i]);
            }
            else return null;
            return all.ToArray();
        }
        catch { return null; }
    }

    private void LoadPackInternal(string id, bool previewAfterLoad)
    {
        int token = Interlocked.Increment(ref loadToken);
        string dir = Path.Combine(soundsDir, id);
        Task.Run(() =>
        {
            var (newBuffers, count) = DecodeFolder(dir);
            if (token != loadToken) return;
            buffers = newBuffers;
            var ranad = new Dictionary<string, List<float[]>>(StringComparer.Ordinal);
            if (id == "ranad_ek")
            {
                foreach (var kv in newBuffers)
                    if (kv.Key.StartsWith("note_", StringComparison.Ordinal) && kv.Value.Count > 0) ranad[kv.Key] = kv.Value;
            }
            ranadBuffers = ranad;
            currentPackKeyCount = count;
            if (previewAfterLoad) PreviewCurrentPack();
            OnStateChange?.Invoke();
        });
    }

    private void LoadMousePackInternal(string id, bool previewAfterLoad)
    {
        int token = Interlocked.Increment(ref mouseLoadToken);
        string dir = Path.Combine(soundsDir, id);
        Task.Run(() =>
        {
            var (newBuffers, _) = DecodeFolder(dir);
            if (token != mouseLoadToken) return;
            mouseBuffers = newBuffers;
            lock (cursorGate) { mouseCursors.Clear(); lastMouseKey = string.Empty; }
            if (previewAfterLoad) PreviewMouse();
            OnStateChange?.Invoke();
        });
    }

    public void SetPack(string id, bool previewAfterLoad = false)
    {
        if (!Packs.MainIds.Contains(id)) return;
        selectedPackId = MainIndexOf(id);
        s.SelectedPackId = id;
        LoadPack(id, previewAfterLoad);
    }

    public void SetMousePack(string id, bool previewAfterLoad = false)
    {
        if (!Packs.MouseIds.Contains(id)) return;
        selectedMousePackId = MouseIndexOf(id);
        s.SelectedMousePackId = id;
        SetMouseEnabled(true);
        LoadMousePack(id, previewAfterLoad);
    }

    private void LoadPack(string id, bool previewAfterLoad) => LoadPackInternal(id, previewAfterLoad);
    private void LoadMousePack(string id, bool previewAfterLoad) => LoadMousePackInternal(id, previewAfterLoad);

    // ---------------------------------------------------------------- playback

    private static readonly int[] NoteOrder =
    {
        // Physical PC scan codes in the same left-to-right, top-to-bottom spirit as the macOS keyCode table.
        0x29, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0A, 0x0B, 0x0C, 0x0D,
        0x10, 0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17, 0x18, 0x19, 0x1A, 0x1B,
        0x1E, 0x1F, 0x20, 0x21, 0x22, 0x23, 0x24, 0x25, 0x26, 0x27, 0x28, 0x2B,
        0x2C, 0x2D, 0x2E, 0x2F, 0x30, 0x31, 0x32, 0x33, 0x34, 0x35,
    };

    public static int NoteIndex(int scanCode)
    {
        for (int i = 0; i < NoteOrder.Length; i++) if (NoteOrder[i] == scanCode) return i;
        return scanCode % 12;
    }

    public static int RanadBar(int scanCode) => (NoteIndex(scanCode) % 14) + 1;

    public void Play(KeyKind kind, KeyAction action, string label, int? scanCode = null)
    {
        if (IsQuiet) return;
        if (!playSpecialKeys && kind == KeyKind.Modifier) return;
        if (action == KeyAction.Release && !playReleaseSounds) return;
        if (action == KeyAction.Press) Interlocked.Increment(ref totalKeyCount);
        string kindStr = kind.ToString().ToLowerInvariant();
        string actionStr = action == KeyAction.Press ? "press" : "release";
        OnPulse?.Invoke(label, kindStr, actionStr);

        float[]? buf = null;
        string packId = SelectedPackId;
        if (packId == "ranad_ek" && action == KeyAction.Press && kind == KeyKind.Letter && scanCode.HasValue)
        {
            string key = $"note_{RanadBar(scanCode.Value):00}_soft";
            if (ranadBuffers.TryGetValue(key, out var arr) && arr.Count > 0) buf = arr[0];
            else if (buffers.TryGetValue("letter_press", out var fb) && fb.Count > 0) buf = fb[0];
        }
        else if (Packs.PitchedIds.Contains(packId) && kind == KeyKind.Letter && scanCode.HasValue &&
                 buffers.TryGetValue(kindStr + "_" + actionStr, out var parr) && parr.Count > 0)
        {
            buf = parr[NoteIndex(scanCode.Value) % parr.Count];
        }
        else
        {
            string key = kindStr + "_" + actionStr;
            if (buffers.TryGetValue(key, out var arr) && arr.Count > 0)
            {
                if (kind == KeyKind.Letter)
                {
                    lock (cursorGate)
                    {
                        if (action == KeyAction.Press) { buf = arr[letterPressCursor % arr.Count]; letterPressCursor++; }
                        else { buf = arr[letterReleaseCursor % arr.Count]; letterReleaseCursor++; }
                    }
                }
                else buf = arr[0];
            }
        }
        if (buf == null) return;
        if (IsQuiet) return; // mute may have been toggled while decoding
        mixer.PushKeyboard(buf, 1f);
    }

    public void PlayMouse(MouseKind kind, KeyAction action = KeyAction.Press)
    {
        if (!mouseSoundEnabled || IsQuiet) return;
        if (action == KeyAction.Release && !playReleaseSounds) return;
        long now = Environment.TickCount64;
        bool wheel = kind == MouseKind.WheelUp || kind == MouseKind.WheelDown;
        if (wheel)
        {
            if (now - lastWheelTicks < 45) return;
            lastWheelTicks = now;
        }
        else if (action == KeyAction.Press)
        {
            if (now - lastMouseClickTicks < 30) return;
            lastMouseClickTicks = now;
            Interlocked.Increment(ref totalMouseCount);
        }
        string label = wheel ? "Wheel" : (kind == MouseKind.Right || kind == MouseKind.Other ? "Right" : "Click");
        OnPulse?.Invoke(label, "mouse", action == KeyAction.Press ? "press" : "release");

        string act = action == KeyAction.Press ? "press" : "release";
        string[] keys = kind switch
        {
            MouseKind.Left => new[] { $"mouse_left_{act}", "mouse_press", "mouse_left_press" },
            MouseKind.Right => new[] { $"mouse_right_{act}", "mouse_press", "mouse_right_press" },
            MouseKind.Other => new[] { $"mouse_right_{act}", "mouse_press" },
            MouseKind.WheelUp => new[] { "mouse_wheel_up", "mouse_wheel" },
            _ => new[] { "mouse_wheel_down", "mouse_wheel" },
        };
        var mb = mouseBuffers;
        string? chosen = null;
        foreach (var k in keys) if (mb.TryGetValue(k, out var a) && a.Count > 0) { chosen = k; break; }
        if (chosen == null) return;
        var arr = mb[chosen];
        float[] buf;
        lock (cursorGate)
        {
            int cursor = mouseCursors.TryGetValue(chosen, out var c) ? c : 0;
            int pick = cursor % arr.Count;
            if (arr.Count > 1 && chosen == lastMouseKey) pick = (pick + 1) % arr.Count;
            mouseCursors[chosen] = cursor + 1;
            lastMouseKey = chosen;
            buf = arr[pick];
        }
        if (IsQuiet) return;
        mixer.PushMouse(buf, kind == MouseKind.Other ? 0.72f : 1f);
    }

    public void PreviewCurrentPack()
    {
        double step = Packs.Get(SelectedPackId).Category == "instrument" ? 0.25 : 0.135;
        (KeyKind, string)[] seq = { (KeyKind.Letter, "K"), (KeyKind.Letter, "l"), (KeyKind.Letter, "a"), (KeyKind.Letter, "w"), (KeyKind.Space, "Space"), (KeyKind.Enter, "Enter") };
        for (int i = 0; i < seq.Length; i++)
        {
            var item = seq[i];
            double t = i * step;
            ScheduleAfter(t, () => Play(item.Item1, KeyAction.Press, item.Item2));
            ScheduleAfter(t + 0.06, () => Play(item.Item1, KeyAction.Release, item.Item2));
        }
    }

    public void PreviewMouse()
    {
        if (!mouseSoundEnabled) SetMouseEnabled(true);
        (double, MouseKind)[] seq = { (0.0, MouseKind.Left), (0.13, MouseKind.Right), (0.28, MouseKind.WheelUp), (0.36, MouseKind.WheelDown), (0.48, MouseKind.Left) };
        foreach (var (t, kind) in seq) ScheduleAfter(t, () => PlayMouse(kind));
    }

    private static void ScheduleAfter(double seconds, Action action)
    {
        if (seconds <= 0) { Task.Run(action); return; }
        var timer = new System.Threading.Timer(_ => { try { action(); } catch { } }, null, TimeSpan.FromSeconds(seconds), Timeout.InfiniteTimeSpan);
        _ = timer;
    }

    public void Dispose()
    {
        if (disposed) return;
        disposed = true;
        try { watchdog.Dispose(); } catch { }
        lock (outputLock)
        {
            try { output?.Stop(); } catch { }
            try { output?.Dispose(); } catch { }
            output = null;
        }
    }
}
