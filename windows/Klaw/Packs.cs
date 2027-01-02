namespace Klaw;

public sealed record PackDef(string Id, string Name, string Category, string Icon);

/// <summary>The 36 Klaw v3.2 voice packs — identical ids, names and ordering to Sources/main.swift.</summary>
public static class Packs
{
    public static readonly PackDef[] All =
    {
        // Keyboards (10)
        new("creamy_thock", "Creamy Thock", "keyboard", "cream"),
        new("cherry_blue", "Cherry Blue", "keyboard", "spark"),
        new("brown_tactile", "MX Brown Tactile", "keyboard", "tactile"),
        new("topre_depth", "Topre Deep", "keyboard", "ripple"),
        new("silent_cream", "Silent ASMR", "keyboard", "moon"),
        new("matcha_linear", "Matcha Linear", "keyboard", "leaf"),
        new("sakura_clicky", "Sakura Clicky", "keyboard", "sakura"),
        new("sumi_ink", "Sumi Ink", "keyboard", "ink"),
        new("take_bamboo", "Take Bamboo", "keyboard", "bamboo"),
        new("washi_origami", "Washi Origami", "keyboard", "fold"),
        // Mouse (1)
        new("kumo_click", "Kumo Click", "mouse", "mouse"),
        // Nature (4)
        new("ame_rain", "Ame Rain", "nature", "rain"),
        new("kawa_stream", "Kawa Stream", "nature", "stream"),
        new("kaze_wind", "Kaze Wind", "nature", "wind"),
        new("yuki_snow", "Yuki Snow", "nature", "snow"),
        // Instruments (5)
        new("koto", "Koto", "instrument", "koto"),
        new("shamisen", "Shamisen", "instrument", "shamisen"),
        new("fue", "Fue", "instrument", "fue"),
        new("taiko", "Taiko", "instrument", "taiko"),
        new("suzu", "Suzu", "instrument", "suzu"),
        // v3.2 premium keyboards and instruments
        new("walnut_tactile", "Walnut Tactile", "keyboard", "tactile"),
        new("ivory_marbly", "Ivory Marbly", "keyboard", "cream"),
        new("aluminium_clack", "Aluminium Clack", "keyboard", "spark"),
        new("gasket_velvet", "Gasket Velvet", "keyboard", "moon"),
        new("hall_effect", "Hall Effect", "keyboard", "ripple"),
        new("upright_piano", "Upright Piano", "instrument", "note"),
        new("nylon_guitar", "Nylon Guitar", "instrument", "koto"),
        new("ranad_ek", "Ranad Ek", "instrument", "taiko"),
        // v3.2 mice
        new("optical_snap", "Optical Snap", "mouse", "mouse"),
        new("mechanical_crisp", "Mechanical Crisp", "mouse", "mouse"),
        new("heavy_alloy", "Heavy Alloy", "mouse", "mouse"),
        new("night_stealth", "Night Stealth", "mouse", "mouse"),
        new("arcade_pulse", "Arcade Pulse", "mouse", "mouse"),
        new("kalimba_tap", "Kalimba Tap", "mouse", "suzu"),
        new("marimba_pop", "Marimba Pop", "mouse", "taiko"),
        new("glass_harp_bells", "Glass Harp Bells", "mouse", "spark"),
    };

    public static readonly HashSet<string> MainIds = new(StringComparer.Ordinal)
    {
        "creamy_thock", "cherry_blue", "brown_tactile", "topre_depth", "silent_cream",
        "matcha_linear", "sakura_clicky", "sumi_ink", "take_bamboo", "washi_origami",
        "ame_rain", "kawa_stream", "kaze_wind", "yuki_snow",
        "koto", "shamisen", "fue", "taiko", "suzu",
        "walnut_tactile", "ivory_marbly", "aluminium_clack", "gasket_velvet", "hall_effect",
        "upright_piano", "nylon_guitar", "ranad_ek",
    };

    public static readonly HashSet<string> MouseIds = new(StringComparer.Ordinal)
    {
        "kumo_click", "optical_snap", "mechanical_crisp", "heavy_alloy", "night_stealth",
        "arcade_pulse", "kalimba_tap", "marimba_pop", "glass_harp_bells",
    };

    public static readonly HashSet<string> PitchedIds = new(StringComparer.Ordinal)
    {
        "upright_piano", "nylon_guitar", "ranad_ek", "koto", "shamisen", "fue", "taiko", "suzu",
    };

    public static PackDef Get(string id) => Array.Find(All, p => p.Id == id) ?? All[0];
}
