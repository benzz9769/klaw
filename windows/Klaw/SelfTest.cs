using System.Text;
using System.Text.Json;

namespace Klaw;

/// <summary>Headless verification runnable on CI: `Klaw.exe --selftest report.txt`. Exercises bundled assets, every WAV decode, the mixer/EQ, call-quiet probe and updater version logic.</summary>
internal static class SelfTest
{
    public static int Run(string outPath)
    {
        var lines = new List<string>();
        void W(string s) => lines.Add(s);
        bool ok = true;
        void Check(bool cond, string what)
        {
            W((cond ? "PASS " : "FAIL ") + what);
            if (!cond) ok = false;
        }

        try
        {
            W("Klaw self-test " + Updater.CurrentVersion);
            string res = AppPaths.ResolveResources();
            W("resources=" + res);
            Check(File.Exists(Path.Combine(res, "index.html")), "Resources/index.html present");
            Check(File.Exists(Path.Combine(res, "Fonts", "Anuphan-Regular.ttf")), "Anuphan font present");
            Check(File.Exists(Path.Combine(res, "Mascot", "keycap.webp")), "Mascot keycap.webp present");
            Check(File.Exists(Path.Combine(res, "Mascot", "keycap@2x.webp")), "Mascot keycap@2x.webp present");
            Check(File.Exists(Path.Combine(res, "Mascot", "icon.png")), "Mascot icon.png present");

            string sounds = Path.Combine(res, "Sounds");
            int packsOk = 0, wavTotal = 0, wavFail = 0;
            foreach (var p in Packs.All)
            {
                string dir = Path.Combine(sounds, p.Id);
                if (!Directory.Exists(dir)) { W("missing pack dir " + p.Id); ok = false; continue; }
                var wavs = Directory.GetFiles(dir, "*.wav");
                if (wavs.Length == 0) { W("empty pack " + p.Id); ok = false; continue; }
                bool packGood = true;
                foreach (var w in wavs)
                {
                    wavTotal++;
                    var pcm = AudioEngine.LoadMonoFile(w);
                    if (pcm == null || pcm.Length == 0) { wavFail++; packGood = false; W("decode failed " + Path.GetFileName(w) + " in " + p.Id); }
                }
                if (packGood) packsOk++;
            }
            Check(packsOk == Packs.All.Length, $"packs decoded {packsOk}/{Packs.All.Length}");
            Check(wavFail == 0, $"wav files decoded {wavTotal - wavFail}/{wavTotal}");
            Check(Packs.All.Length == 36, "36 packs defined");
            Check(Packs.MainIds.Count == 27 && Packs.MouseIds.Count == 9, "27 keyboard voices + 9 mouse voices");
            Check(Packs.PitchedIds.Count == 8, "8 pitched packs");

            // Every manifest entry must exist on disk.
            int manifestEntries = 0, manifestMissing = 0;
            string manifestPath = Path.Combine(sounds, "manifest.json");
            Check(File.Exists(manifestPath), "manifest.json present");
            if (File.Exists(manifestPath))
            {
                using var mdoc = JsonDocument.Parse(File.ReadAllText(manifestPath));
                foreach (var pack in mdoc.RootElement.EnumerateObject())
                {
                    foreach (var ev in pack.Value.EnumerateObject())
                    {
                        foreach (var file in ev.Value.EnumerateArray())
                        {
                            manifestEntries++;
                            string f = Path.Combine(sounds, pack.Name == "ambience" ? "ambience" : pack.Name, file.GetString() ?? "");
                            if (!File.Exists(f)) { manifestMissing++; if (manifestMissing <= 5) W("manifest missing " + f); }
                        }
                    }
                }
            }
            Check(manifestMissing == 0 && manifestEntries > 700, $"manifest entries exist {manifestEntries - manifestMissing}/{manifestEntries}");

            // Ambience decode.
            int ambOk = 0;
            foreach (var scene in new[] { "rain", "stream", "wind" })
            {
                var data = AudioEngine.LoadStereoFile(Path.Combine(sounds, "ambience", scene + ".wav"));
                if (data != null && data.Length > 48000 * 2) ambOk++;
                else W("ambience decode failed " + scene);
            }
            Check(ambOk == 3, $"ambience decoded {ambOk}/3");

            // Mixer + tone EQ + ambience fade offline render.
            var mixer = new KlawMixer();
            var silence = new float[1920];
            mixer.Read(silence, 0, silence.Length);
            Check(silence.All(s => s == 0f), "idle mixer outputs digital silence");

            var kb = AudioEngine.DecodeFolder(Path.Combine(sounds, "hall_effect"));
            var ms = AudioEngine.DecodeFolder(Path.Combine(sounds, "optical_snap"));
            var rain = AudioEngine.LoadStereoFile(Path.Combine(sounds, "ambience", "rain.wav"));
            Check(kb.Buffers.TryGetValue("letter_press", out var lp) && lp.Count > 0, "hall_effect letter_press buffers");
            Check(ms.Buffers.Count > 0, "optical_snap mouse buffers");
            mixer.SetBusGains(0.72f, 0.85f);
            mixer.SetTone(0.65);
            if (rain != null) mixer.AmbienceLoad(rain, true, 0.4f);
            if (lp != null && lp.Count > 0)
                for (int i = 0; i < 4; i++) mixer.PushKeyboard(lp[i % lp.Count], 1f);
            if (ms.Buffers.TryGetValue("mouse_left_press", out var ml) && ml.Count > 0) mixer.PushMouse(ml[0], 1f);
            float peak = 0f; bool finite = true; bool nonZero = false;
            var block = new float[960];
            for (int i = 0; i < 60; i++)
            {
                mixer.Read(block, 0, block.Length);
                foreach (var s in block)
                {
                    if (float.IsNaN(s) || float.IsInfinity(s)) finite = false;
                    float a = Math.Abs(s);
                    if (a > 1.0001f) finite = false;
                    if (a > peak) peak = a;
                    if (a > 0.0001f) nonZero = true;
                }
            }
            Check(finite && nonZero && peak > 0.001f, $"mixer renders audio peak={peak:F4}");
            mixer.SetTone(-1.0);
            mixer.SetTone(1.0);
            mixer.PushKeyboard(new float[] { 0.25f, -0.25f, 0.5f }, 1f);
            var b2 = new float[480];
            mixer.Read(b2, 0, b2.Length);
            Check(b2.All(s => !float.IsNaN(s) && Math.Abs(s) <= 1.0001f), "tone extremes remain finite/clamped");
            mixer.AmbienceFadeTo(0f, 0.05);
            mixer.AmbienceStop();
            mixer.SilenceAll();

            // Call-quiet probe must never throw on any machine state.
            bool callProbeOk;
            bool callActive = false;
            try { callActive = CallQuietDetector.IsCallActive(); callProbeOk = true; }
            catch (Exception ex) { callProbeOk = false; W("callquiet exception " + ex.Message); }
            Check(callProbeOk, $"call-quiet detector runs (active={callActive})");

            // Updater logic.
            Check(Updater.CurrentVersion == "3.2.0", "app version is 3.2.0");
            Check(Updater.Compare("v3.3.0", "3.2.0") > 0, "newer release detected");
            Check(Updater.Compare("v3.2.0", "3.2.0") == 0, "same version is up to date");
            Check(Updater.Compare("v3.1.9", "3.2.0") < 0, "older release ignored");
            Check(Updater.ParseVersion("v3.10.2").Equals(new Version(3, 10, 2)), "version parsing 3.10.2");
            Check(Updater.AssetName == "Klaw-win-x64.zip", "Windows release asset name");
        }
        catch (Exception ex)
        {
            ok = false;
            W("EXCEPTION " + ex);
        }

        W(ok ? "SELFTEST OK" : "SELFTEST FAILED");
        try
        {
            File.WriteAllText(outPath, string.Join(Environment.NewLine, lines) + Environment.NewLine, new UTF8Encoding(false));
        }
        catch { }
        return ok ? 0 : 1;
    }
}
