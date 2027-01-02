using System.Text.Json;

namespace Klaw;

/// <summary>Persistent user settings stored at %APPDATA%\Klaw\settings.json (mirrors UserDefaults keys on macOS).</summary>
public sealed class AppSettings
{
    public string SelectedPackId { get; set; } = "creamy_thock";
    public string SelectedMousePackId { get; set; } = "kumo_click";
    public double Volume { get; set; } = 0.72;
    public double Tone { get; set; } = 0.0;
    public bool GlobalListenEnabled { get; set; } = true;
    public bool PlayRepeatOnHold { get; set; } = false;
    public bool PlaySpecialKeys { get; set; } = true;
    public bool PlayReleaseSounds { get; set; } = true;
    public bool MouseSoundEnabled { get; set; } = true;
    public double MouseVolume { get; set; } = 0.85;
    public bool AutoQuietInCalls { get; set; } = true;
    public bool Muted { get; set; } = false;
    public double EffectLevel { get; set; } = 0.8;
    public string AmbienceScene { get; set; } = "none";
    public double AmbienceVolume { get; set; } = 0.4;
    public string AppearanceMode { get; set; } = "light";
    public int? WindowX { get; set; }
    public int? WindowY { get; set; }
    public int? WindowW { get; set; }
    public int? WindowH { get; set; }

    private static readonly JsonSerializerOptions JsonOptions = new() { WriteIndented = true };

    public static string DataDir => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Klaw");
    private static string FilePath => Path.Combine(DataDir, "settings.json");

    public static AppSettings Load()
    {
        try
        {
            if (File.Exists(FilePath))
            {
                var loaded = JsonSerializer.Deserialize<AppSettings>(File.ReadAllText(FilePath), JsonOptions);
                if (loaded != null) { loaded.Sanitize(); return loaded; }
            }
        }
        catch { /* corrupt settings fall back to defaults */ }
        return new AppSettings();
    }

    private void Sanitize()
    {
        if (!Packs.MainIds.Contains(SelectedPackId)) SelectedPackId = "creamy_thock";
        if (!Packs.MouseIds.Contains(SelectedMousePackId)) SelectedMousePackId = "kumo_click";
        Volume = Math.Clamp(Volume, 0, 1);
        MouseVolume = Math.Clamp(MouseVolume, 0, 1);
        Tone = Math.Clamp(Tone, -1, 1);
        EffectLevel = Math.Clamp(EffectLevel, 0, 1);
        AmbienceVolume = Math.Clamp(AmbienceVolume, 0, 1);
        if (AmbienceScene != "rain" && AmbienceScene != "stream" && AmbienceScene != "wind") AmbienceScene = "none";
        if (AppearanceMode != "dark" && AppearanceMode != "light") AppearanceMode = "light";
    }

    public void Save()
    {
        try
        {
            Directory.CreateDirectory(DataDir);
            File.WriteAllText(FilePath, JsonSerializer.Serialize(this, JsonOptions));
        }
        catch { /* never crash the app because settings could not be written */ }
    }
}

/// <summary>Locates bundled Resources (index.html, Mascot, Fonts, Sounds) next to the executable.</summary>
public static class AppPaths
{
    public static string ResolveResources()
    {
        var baseDir = AppContext.BaseDirectory;
        var bundled = Path.Combine(baseDir, "Resources");
        if (File.Exists(Path.Combine(bundled, "index.html"))) return bundled;
        // Development fallback: walk up from bin/ to the repository root.
        var dir = new DirectoryInfo(baseDir);
        for (int i = 0; i < 6 && dir != null; i++, dir = dir.Parent)
        {
            var candidate = Path.Combine(dir.FullName, "Resources");
            if (File.Exists(Path.Combine(candidate, "index.html")) && Directory.Exists(Path.Combine(candidate, "Sounds"))) return candidate;
        }
        return bundled;
    }
}
