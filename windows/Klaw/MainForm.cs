using System.Diagnostics;
using System.Drawing;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Security.Principal;
using System.Text.Json;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Win32;
using WebView2Control = Microsoft.Web.WebView2.WinForms.WebView2;

namespace Klaw;

/// <summary>
/// Borderless 740×500 window hosting the shared Resources/index.html in WebView2,
/// with a Windows caption overlay, tray icon, global input hooks and audio engine.
/// </summary>
public sealed class MainForm : Form
{
    // Win32
    private const int WM_NCLBUTTONDOWN = 0xA1;
    private const int HTCAPTION = 2;
    private const int WM_SETTINGCHANGE = 0x001A;
    private const int WM_GETMINMAXINFO = 0x0024;
    private const int DWMWA_USE_IMMERSIVE_DARK_MODE = 20;
    private const int DWMWA_WINDOW_CORNER_PREFERENCE = 33;
    private const int DWMWCP_ROUND = 2;
    [DllImport("user32.dll")] private static extern bool ReleaseCapture();
    [DllImport("user32.dll")] private static extern IntPtr SendMessage(IntPtr hWnd, int msg, IntPtr wParam, IntPtr lParam);
    [DllImport("user32.dll")] private static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")] private static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    [DllImport("dwmapi.dll")] private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int value, int size);
    [DllImport("user32.dll")] private static extern IntPtr MonitorFromWindow(IntPtr hwnd, uint flags);
    [DllImport("user32.dll", CharSet = CharSet.Auto)] private static extern bool GetMonitorInfo(IntPtr hMonitor, ref MONITORINFO lpmi);

    [StructLayout(LayoutKind.Sequential)] private struct POINT { public int x; public int y; }
    [StructLayout(LayoutKind.Sequential)] private struct MINMAXINFO { public POINT reserved, maxSize, maxPosition, minTrackSize, maxTrackSize; }
    [StructLayout(LayoutKind.Sequential)] private struct RECT { public int left, top, right, bottom; }
    [StructLayout(LayoutKind.Sequential)] private struct MONITORINFO { public int cbSize; public RECT rcMonitor, rcWork; public uint dwFlags; }

    private readonly AppSettings settings;
    private readonly string resourcesDir;
    private readonly AudioEngine engine;
    private readonly InputHooks hooks;
    private readonly Updater updater;
    private readonly Icon appIcon;
    private readonly WebView2Control webView;
    private readonly NotifyIcon tray;
    private readonly ContextMenuStrip trayMenu;

    private bool coreReady, pageReady, exiting, stateSent;
    private DateTime lastCallActivityUtc = DateTime.MinValue;
    private readonly System.Windows.Forms.Timer autoUpdateTimer;
    private readonly string? smokePath;
    private readonly int smokeSeconds;
    private bool smokeStarted;
    public int SmokeExitCode { get; private set; }

    public MainForm(string? smokeOutPath = null, int smokeTimeoutSeconds = 10)
    {
        smokePath = smokeOutPath;
        smokeSeconds = smokeTimeoutSeconds;
        settings = AppSettings.Load();
        resourcesDir = AppPaths.ResolveResources();
        appIcon = LoadAppIcon();

        Text = "Klaw";
        Icon = appIcon;
        FormBorderStyle = FormBorderStyle.None;
        StartPosition = FormStartPosition.Manual;
        MinimumSize = new Size(700, 470);
        AutoScaleMode = AutoScaleMode.None;
        DoubleBuffered = true;
        KeyPreview = false;
        PositionWindow();

        engine = new AudioEngine(settings, resourcesDir);
        hooks = new InputHooks(engine);
        updater = new Updater();

        engine.OnPulse += (label, kind, action) =>
        {
            if (IsHandleCreated && !exiting) BeginInvoke(new Action(() => PushPulse(label, kind, action)));
        };
        engine.OnStateChange += () =>
        {
            if (IsHandleCreated && !exiting) BeginInvoke(new Action(PushState));
        };
        updater.OnChange += () =>
        {
            if (IsHandleCreated && !exiting) BeginInvoke(new Action(PushState));
        };
        updater.OnRequestExit += () =>
        {
            if (IsHandleCreated) BeginInvoke(new Action(ExitApp));
            else OnRequestExitDirect();
        };

        ApplyAppearance(settings.AppearanceMode, save: false);

        webView = new WebView2Control { Dock = DockStyle.Fill };
        Controls.Add(webView);

        trayMenu = new ContextMenuStrip();
        trayMenu.Opening += (_, _) => BuildTrayMenuItems();
        tray = new NotifyIcon { Icon = appIcon, Text = "Klaw", Visible = true, ContextMenuStrip = trayMenu };
        tray.DoubleClick += (_, _) => ShowMainWindow();
        tray.MouseClick += (_, e) => { if (e.Button == MouseButtons.Left) ShowMainWindow(); };

        autoUpdateTimer = new System.Windows.Forms.Timer { Interval = 1200 };
        autoUpdateTimer.Tick += (_, _) => { autoUpdateTimer.Stop(); updater.Check(userInitiated: false); };

        Load += async (_, _) => await InitWebViewAsync();
        Shown += (_, _) =>
        {
            hooks.EnsureInstalled();
            StartCallQuietLoop();
            if (smokePath == null) autoUpdateTimer.Start();
            else StartSmokeTest();
        };
        Resize += (_, _) => NotifyWindowState();
    }

    private void OnRequestExitDirect()
    {
        exiting = true;
        Application.Exit();
    }

    private void PositionWindow()
    {
        var primary = Screen.PrimaryScreen ?? Screen.AllScreens.FirstOrDefault();
        Rectangle wa = primary?.WorkingArea ?? new Rectangle(0, 0, 1280, 720);
        int w = Math.Clamp(settings.WindowW ?? 740, MinimumSize.Width, Math.Max(MinimumSize.Width, wa.Width));
        int h = Math.Clamp(settings.WindowH ?? 500, MinimumSize.Height, Math.Max(MinimumSize.Height, wa.Height));
        int x = settings.WindowX ?? wa.X + (wa.Width - w) / 2;
        int y = settings.WindowY ?? wa.Y + (wa.Height - h) / 2;
        var screen = Screen.AllScreens.FirstOrDefault(sc => sc.WorkingArea.IntersectsWith(new Rectangle(x, y, w, h))) ?? primary;
        if (screen != null)
        {
            var area = screen.WorkingArea;
            x = Math.Max(area.Left, Math.Min(x, Math.Max(area.Left, area.Right - w)));
            y = Math.Max(area.Top, Math.Min(y, Math.Max(area.Top, area.Bottom - h)));
        }
        Bounds = new Rectangle(x, y, w, h);
    }

    private void SaveWindowBounds()
    {
        try
        {
            if (WindowState == FormWindowState.Normal && Visible && Width >= MinimumSize.Width && Height >= MinimumSize.Height)
            {
                settings.WindowX = Left; settings.WindowY = Top; settings.WindowW = Width; settings.WindowH = Height;
            }
        }
        catch { }
    }

    private static Icon LoadAppIcon()
    {
        try
        {
            var asm = Assembly.GetExecutingAssembly();
            using var stream = asm.GetManifestResourceStream("Klaw.klaw.ico");
            if (stream != null) return new Icon(stream);
        }
        catch { }
        try { return Icon.ExtractAssociatedIcon(Environment.ProcessPath!) ?? SystemIcons.Application; } catch { return SystemIcons.Application; }
    }

    protected override CreateParams CreateParams
    {
        get
        {
            var cp = base.CreateParams;
            cp.ClassStyle |= 0x20000; // CS_DROPSHADOW for a soft borderless shadow
            return cp;
        }
    }

    protected override void OnHandleCreated(EventArgs e)
    {
        base.OnHandleCreated(e);
        ApplyDwmChrome(settings.AppearanceMode == "dark");
    }

    private void ApplyDwmChrome(bool dark)
    {
        try
        {
            int pref = DWMWCP_ROUND;
            DwmSetWindowAttribute(Handle, DWMWA_WINDOW_CORNER_PREFERENCE, ref pref, sizeof(int));
            int flag = dark ? 1 : 0;
            DwmSetWindowAttribute(Handle, DWMWA_USE_IMMERSIVE_DARK_MODE, ref flag, sizeof(int));
        }
        catch { }
    }

    protected override void WndProc(ref Message m)
    {
        if (Program.ShowMessage != 0 && (uint)m.Msg == Program.ShowMessage)
        {
            ShowMainWindow();
            return;
        }
        if (m.Msg == WM_GETMINMAXINFO && m.LParam != IntPtr.Zero)
        {
            // Borderless forms otherwise maximize over the taskbar; clamp to the monitor work area.
            try
            {
                var mmi = Marshal.PtrToStructure<MINMAXINFO>(m.LParam);
                IntPtr mon = MonitorFromWindow(Handle, 2 /* MONITOR_DEFAULTTONEAREST */);
                var mi = new MONITORINFO { cbSize = Marshal.SizeOf<MONITORINFO>() };
                if (mon != IntPtr.Zero && GetMonitorInfo(mon, ref mi))
                {
                    mmi.maxPosition.x = mi.rcWork.left - mi.rcMonitor.left;
                    mmi.maxPosition.y = mi.rcWork.top - mi.rcMonitor.top;
                    mmi.maxSize.x = mi.rcWork.right - mi.rcWork.left;
                    mmi.maxSize.y = mi.rcWork.bottom - mi.rcWork.top;
                    mmi.minTrackSize.x = MinimumSize.Width;
                    mmi.minTrackSize.y = MinimumSize.Height;
                    Marshal.StructureToPtr(mmi, m.LParam, false);
                    return;
                }
            }
            catch { }
        }
        base.WndProc(ref m);
    }

    // ---------------------------------------------------------------- appearance

    private static Color ColorForMode(string mode) => mode == "dark" ? Color.FromArgb(0x16, 0x13, 0x10) : Color.FromArgb(0xF1, 0xED, 0xE3);

    private void ApplyAppearance(string mode, bool save)
    {
        mode = mode == "dark" ? "dark" : "light";
        var color = ColorForMode(mode);
        BackColor = color;
        if (webView != null) webView.DefaultBackgroundColor = color;
        if (IsHandleCreated) ApplyDwmChrome(mode == "dark");
        if (save) { settings.AppearanceMode = mode; settings.Save(); }
    }

    // ---------------------------------------------------------------- WebView2

    private static string ReadShim()
    {
        using var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("Klaw.AppShim.js");
        if (s == null) return string.Empty;
        using var r = new StreamReader(s);
        return r.ReadToEnd();
    }

    private async Task InitWebViewAsync()
    {
        try
        {
            string udf = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Klaw", "WebView2");
            Directory.CreateDirectory(udf);
            var env = await CoreWebView2Environment.CreateAsync(null, udf, null);
            await webView.EnsureCoreWebView2Async(env);
            var core = webView.CoreWebView2;
            core.Settings.AreDefaultContextMenusEnabled = false;
            core.Settings.AreDevToolsEnabled = false;
            core.Settings.IsStatusBarEnabled = false;
            core.Settings.IsZoomControlEnabled = false;
            core.Settings.AreBrowserAcceleratorKeysEnabled = false;
            core.Settings.IsPinchZoomEnabled = false;
            core.Settings.IsSwipeNavigationEnabled = false;
            core.SetVirtualHostNameToFolderMapping("klaw.app", resourcesDir, CoreWebView2HostResourceAccessKind.Allow);
            string shim = ReadShim();
            if (shim.Length > 0) await core.AddScriptToExecuteOnDocumentCreatedAsync(shim);
            core.WebMessageReceived += OnWebMessage;
            core.NavigationCompleted += (_, e) =>
            {
                pageReady = e.IsSuccess;
                if (pageReady) { PushState(); NotifyWindowState(); }
            };
            coreReady = true;
            core.Navigate("https://klaw.app/index.html");
        }
        catch (Exception ex)
        {
            exiting = true;
            if (smokePath != null)
            {
                try
                {
                    File.WriteAllText(smokePath, "Klaw smoke test " + Updater.CurrentVersion + Environment.NewLine +
                        "FAIL WebView2 init: " + ex + Environment.NewLine + "SMOKE FAILED" + Environment.NewLine);
                }
                catch { }
                SmokeExitCode = 1;
                try { Close(); } catch { }
                Application.Exit();
                return;
            }
            try
            {
                MessageBox.Show(
                    "Klaw ต้องใช้ Microsoft Edge WebView2 Runtime จึงจะแสดงหน้าตาแอปได้\n" +
                    "Klaw needs the Microsoft Edge WebView2 Runtime to display its interface.\n\n" +
                    "กำลังเปิดหน้าดาวน์โหลดให้… / Opening the download page…\n(" + ex.Message + ")",
                    "Klaw", MessageBoxButtons.OK, MessageBoxIcon.Error);
            }
            catch { }
            try { Process.Start(new ProcessStartInfo("https://go.microsoft.com/fwlink/p/?LinkId=2124703") { UseShellExecute = true }); } catch { }
            try { Close(); } catch { }
            Application.Exit();
        }
    }

    private static string? Str(JsonElement o, string name) =>
        o.TryGetProperty(name, out var v) && v.ValueKind == JsonValueKind.String ? v.GetString() : null;

    private static bool Bool(JsonElement o, string name) =>
        o.TryGetProperty(name, out var v) && v.ValueKind == JsonValueKind.True;

    private static double? Num(JsonElement o, string name) =>
        o.TryGetProperty(name, out var v) && v.ValueKind == JsonValueKind.Number && v.TryGetDouble(out var d) ? d : null;

    private void OnWebMessage(object? sender, CoreWebView2WebMessageReceivedEventArgs e)
    {
        JsonDocument doc;
        try { doc = JsonDocument.Parse(e.WebMessageAsJson); }
        catch { return; }
        using (doc)
        {
            var root = doc.RootElement;
            if (root.ValueKind != JsonValueKind.Object) return;
            string? type = Str(root, "type");
            if (type == null) return;
            try { HandleWebMessage(type, root); }
            catch { /* ignore malformed messages */ }
        }
    }

    private void HandleWebMessage(string type, JsonElement root)
    {
        switch (type)
        {
            case "ready":
                PushState();
                break;

            case "play":
            {
                string kindStr = Str(root, "kind") ?? "letter";
                string label = Str(root, "label") ?? "Key";
                string actionStr = Str(root, "action") ?? "press";
                KeyKind kind = kindStr switch
                {
                    "space" => KeyKind.Space,
                    "enter" => KeyKind.Enter,
                    "backspace" => KeyKind.Backspace,
                    "modifier" => KeyKind.Modifier,
                    "punct" => KeyKind.Punct,
                    _ => KeyKind.Letter,
                };
                KeyAction action = actionStr == "release" ? KeyAction.Release : KeyAction.Press;
                int? keyCode = null;
                if (root.TryGetProperty("keyCode", out var kc) && kc.ValueKind == JsonValueKind.Number && kc.TryGetInt32(out var kcv)) keyCode = kcv;
                engine.Play(kind, action, label, keyCode);
                break;
            }

            case "setPack":
            {
                string? id = Str(root, "id");
                if (id != null)
                {
                    bool preview = Bool(root, "preview");
                    if (Packs.MouseIds.Contains(id)) engine.SetMousePack(id, preview);
                    else engine.SetPack(id, preview);
                    settings.Save();
                    PushState();
                }
                break;
            }

            case "setSetting":
            {
                string? key = Str(root, "key");
                if (key == null) break;
                switch (key)
                {
                    case "volume": { var v = Num(root, "value"); if (v.HasValue) engine.SetVolume(v.Value); break; }
                    case "tone": { var v = Num(root, "value"); if (v.HasValue) engine.SetTone(v.Value); break; }
                    case "globalListenEnabled": engine.SetGlobalListen(Bool(root, "value")); hooks.EnsureInstalled(); break;
                    case "playRepeatOnHold": engine.SetPlayRepeat(Bool(root, "value")); break;
                    case "playSpecialKeys": engine.SetPlaySpecial(Bool(root, "value")); break;
                    case "playReleaseSounds": engine.SetPlayRelease(Bool(root, "value")); break;
                    case "mouseSoundEnabled": engine.SetMouseEnabled(Bool(root, "value")); break;
                    case "mouseVolume": { var v = Num(root, "value"); if (v.HasValue) engine.SetMouseVolume(v.Value); break; }
                    case "autoQuietInCalls": engine.SetAutoQuiet(Bool(root, "value")); break;
                    case "effectLevel": { var v = Num(root, "value"); if (v.HasValue) engine.SetEffectLevel(v.Value); break; }
                    case "muted": engine.SetMuted(Bool(root, "value")); break;
                    case "ambienceScene": { string? v = Str(root, "value"); if (v != null) engine.SetAmbienceScene(v); break; }
                    case "ambienceVolume": { var v = Num(root, "value"); if (v.HasValue) engine.SetAmbienceVolume(v.Value); break; }
                }
                settings.Save();
                PushState();
                break;
            }

            case "preview":
                engine.PreviewCurrentPack();
                break;

            case "previewMouse":
                engine.PreviewMouse();
                break;

            case "setAppearance":
            {
                string? mode = Str(root, "mode");
                if (mode != null) ApplyAppearance(mode, save: true);
                break;
            }

            case "openAccessibility":
            case "openInputMonitoring":
            case "runAsAdmin":
                RestartAsAdministrator();
                break;

            case "recheck":
            case "requestPermission":
                hooks.Restart();
                PushState();
                break;

            case "checkUpdate":
                updater.Check(userInitiated: true);
                break;

            case "installUpdate":
                updater.InstallAvailableUpdate();
                break;

            case "openRelease":
                updater.OpenReleasePage();
                break;

            case "window":
                HandleWindowCommand(Str(root, "action"), Str(root, "edge"));
                break;
        }
    }

    private void HandleWindowCommand(string? action, string? edge)
    {
        switch (action)
        {
            case "drag":
                BeginNativeDrag();
                break;
            case "minimize":
                WindowState = FormWindowState.Minimized;
                break;
            case "maximize":
                ToggleMaximize();
                break;
            case "close":
                HideToTray();
                break;
            case "resize":
                BeginNativeResize(edge);
                break;
        }
    }

    private void BeginNativeDrag()
    {
        try
        {
            ReleaseCapture();
            SendMessage(Handle, WM_NCLBUTTONDOWN, (IntPtr)HTCAPTION, IntPtr.Zero);
        }
        catch { }
    }

    private void BeginNativeResize(string? edge)
    {
        if (WindowState != FormWindowState.Normal || string.IsNullOrEmpty(edge)) return;
        int ht = edge switch
        {
            "l" => 10, "r" => 11, "t" => 12, "b" => 15,
            "lt" or "tl" => 13, "rt" or "tr" => 14, "lb" or "bl" => 16, "rb" or "br" => 17,
            _ => 0,
        };
        if (ht == 0) return;
        try
        {
            ReleaseCapture();
            SendMessage(Handle, WM_NCLBUTTONDOWN, (IntPtr)ht, IntPtr.Zero);
        }
        catch { }
    }

    private void ToggleMaximize()
    {
        if (WindowState == FormWindowState.Maximized) WindowState = FormWindowState.Normal;
        else WindowState = FormWindowState.Maximized;
        NotifyWindowState();
    }

    private void NotifyWindowState()
    {
        if (!coreReady || exiting) return;
        SendToWeb(new Dictionary<string, object?>
        {
            ["type"] = "winState",
            ["maximized"] = WindowState == FormWindowState.Maximized,
        });
    }

    private void SendToWeb(Dictionary<string, object?> payload)
    {
        if (!coreReady || exiting) return;
        try { webView.CoreWebView2?.PostWebMessageAsJson(JsonSerializer.Serialize(payload)); }
        catch { }
    }

    private void PushState()
    {
        if (exiting || engine == null) return;
        hooks.EnsureInstalled();
        var e = engine;
        var u = updater;
        var state = new Dictionary<string, object?>
        {
            ["type"] = "state",
            ["selectedPackId"] = e.SelectedPackId,
            ["selectedMousePackId"] = e.SelectedMousePackId,
            ["volume"] = e.Volume,
            ["tone"] = e.Tone,
            ["globalListenEnabled"] = e.GlobalListenEnabled,
            ["playRepeatOnHold"] = e.PlayRepeatOnHold,
            ["playSpecialKeys"] = e.PlaySpecialKeys,
            ["playReleaseSounds"] = e.PlayReleaseSounds,
            ["mouseSoundEnabled"] = e.MouseSoundEnabled,
            ["mouseVolume"] = e.MouseVolume,
            ["autoQuietInCalls"] = e.AutoQuietInCalls,
            ["effectLevel"] = e.EffectLevel,
            ["appVersion"] = Updater.CurrentVersion,
            ["updatePhase"] = u.CurrentPhase.ToString(),
            ["updateMessage"] = u.Message,
            ["updateLatestVersion"] = u.LatestVersion,
            ["callQuietActive"] = e.AutoQuietInCalls && e.CallActive,
            ["ambienceScene"] = e.AmbienceScene,
            ["ambienceVolume"] = e.AmbienceVolume,
            ["muted"] = e.Muted,
            ["totalKeyCount"] = e.TotalKeyCount,
            ["totalMouseCount"] = e.TotalMouseCount,
            ["currentPackKeyCount"] = e.CurrentPackKeyCount,
            ["accessibilityTrusted"] = hooks.Ready,
            ["packs"] = Packs.All.Select(p => new Dictionary<string, object?>
            {
                ["id"] = p.Id, ["name"] = p.Name, ["category"] = p.Category, ["icon"] = p.Icon,
            }).ToArray(),
        };
        SendToWeb(state);
        if (coreReady) stateSent = true;
    }

    // ---------------------------------------------------------------- smoke test (CI)

    private async void StartSmokeTest()
    {
        if (smokeStarted || smokePath == null) return;
        smokeStarted = true;
        var lines = new List<string>();
        bool ok = true;
        void W(string s) => lines.Add(s);
        void Check(bool cond, string what) { W((cond ? "PASS " : "FAIL ") + what); if (!cond) ok = false; }
        try
        {
            W("Klaw smoke test " + Updater.CurrentVersion);
            var deadline = DateTime.UtcNow.AddSeconds(smokeSeconds);
            while (DateTime.UtcNow < deadline && !(coreReady && pageReady && stateSent))
                await Task.Delay(150);
            Check(coreReady, "WebView2 environment + CoreWebView2 ready");
            Check(pageReady, "UI page loaded (NavigationCompleted)");
            Check(stateSent, "state message posted to page");
            await Task.Delay(600);
            string dom = "";
            if (coreReady)
            {
                try
                {
                    dom = await webView.CoreWebView2.ExecuteScriptAsync(
                        "(function(){return JSON.stringify({captions:document.querySelectorAll('.win-cap').length," +
                        "hero:(document.getElementById('heroName')||{}).textContent||''," +
                        "ax:(document.getElementById('axState')||{}).textContent||''," +
                        "version:(document.getElementById('appVersionLine')||{}).textContent||''," +
                        "hasKlaw:!!window.klaw,shim:!!window.__klawWinShim,cards:document.querySelectorAll('.soundchip').length});})()");
                }
                catch (Exception ex) { dom = "ERR " + ex.Message; }
            }
            W("dom=" + dom);
            string domText = dom ?? "";
            // ExecuteScriptAsync returns a JSON-encoded string literal; unwrap it before matching.
            try { var unwrapped = JsonSerializer.Deserialize<string>(domText); if (unwrapped != null) domText = unwrapped; } catch { }
            Check(domText.Contains("\"shim\":true"), "Windows shim executed before page scripts");
            Check(domText.Contains("\"captions\":3"), "caption buttons injected (3)");
            Check(domText.Contains("\"hasKlaw\":true"), "window.klaw bridge available");
            Check(domText.Contains("Klaw 3.2.0"), "page shows version 3.2.0");
            Check(domText.Contains("\"ax\":\"พร้อม\"") || domText.Contains("\"ax\":\"Ready\""), "state rendered (input hooks ready)");
            Check(Packs.MouseIds.Contains(engine.SelectedMousePackId), "selected mouse pack resolves from mouse list (" + engine.SelectedMousePackId + ")");
            Check(hooks.Ready, "WH_KEYBOARD_LL hook installed");
            Check(hooks.MouseReady, "WH_MOUSE_LL hook installed");

            // Wait for the default pack to decode, then click Preview in the real page: WebView2 → host → engine.
            deadline = DateTime.UtcNow.AddSeconds(5);
            while (DateTime.UtcNow < deadline && engine.CurrentPackKeyCount == 0) await Task.Delay(100);
            Check(engine.CurrentPackKeyCount > 0, $"default pack decoded ({engine.CurrentPackKeyCount} sounds)");
            if (coreReady)
            {
                try { await webView.CoreWebView2.ExecuteScriptAsync("document.getElementById('previewBtn').click(); true"); } catch { }
            }
            await Task.Delay(1500);
            Check(engine.TotalKeyCount >= 6, $"preview via UI triggered engine plays (totalKeyCount={engine.TotalKeyCount})");
            W($"selectedPack={engine.SelectedPackId} selectedMousePack={engine.SelectedMousePackId} keyCount={engine.CurrentPackKeyCount}");
        }
        catch (Exception ex)
        {
            ok = false;
            W("EXCEPTION " + ex);
        }
        W(ok ? "SMOKE OK" : "SMOKE FAILED");
        try { File.WriteAllText(smokePath!, string.Join(Environment.NewLine, lines) + Environment.NewLine, new System.Text.UTF8Encoding(false)); } catch { }
        SmokeExitCode = ok ? 0 : 1;
        ExitApp();
    }

    private void PushPulse(string label, string kind, string action)
    {
        if (!Visible || WindowState == FormWindowState.Minimized) return;
        SendToWeb(new Dictionary<string, object?>
        {
            ["type"] = "pulse",
            ["label"] = label,
            ["kind"] = kind,
            ["action"] = action,
            ["totalKeyCount"] = engine.TotalKeyCount,
            ["totalMouseCount"] = engine.TotalMouseCount,
        });
    }

    // ---------------------------------------------------------------- call quiet

    private async void StartCallQuietLoop()
    {
        while (!exiting && !IsDisposed)
        {
            try
            {
                if (engine.AutoQuietInCalls)
                {
                    bool detected = await Task.Run(() =>
                    {
                        try { return CallQuietDetector.IsCallActive(); }
                        catch { return false; }
                    });
                    if (exiting || IsDisposed) break;
                    if (detected)
                    {
                        lastCallActivityUtc = DateTime.UtcNow;
                        if (!engine.CallActive) { engine.SetCallActive(true); PushState(); }
                    }
                    else if (engine.CallActive && (DateTime.UtcNow - lastCallActivityUtc).TotalMilliseconds > 1400)
                    {
                        engine.SetCallActive(false);
                        PushState();
                    }
                }
            }
            catch { }
            try { await Task.Delay(600); } catch { break; }
        }
    }

    // ---------------------------------------------------------------- window & tray

    private void HideToTray()
    {
        SaveWindowBounds();
        settings.Save();
        Hide();
    }

    public void ShowMainWindow()
    {
        if (!Visible) Show();
        if (WindowState == FormWindowState.Minimized) WindowState = FormWindowState.Normal;
        Activate();
        try { SetForegroundWindow(Handle); } catch { }
    }

    private static ToolStripMenuItem MenuItem(string text, Action onClick, bool checkable = false, bool isChecked = false)
    {
        var item = new ToolStripMenuItem(text);
        if (checkable) item.Checked = isChecked;
        item.Click += (_, _) => { try { onClick(); } catch { } };
        return item;
    }

    private void BuildTrayMenuItems()
    {
        var e = engine;
        trayMenu.Items.Clear();
        trayMenu.Items.Add(MenuItem("เปิดหน้าต่าง Klaw", ShowMainWindow));
        trayMenu.Items.Add(new ToolStripSeparator());
        trayMenu.Items.Add(MenuItem(e.Muted ? "เปิดเสียงกลับ" : "หยุดเสียงชั่วคราว", () =>
        {
            e.SetMuted(!e.Muted); settings.Save(); PushState();
        }));

        var packsItem = new ToolStripMenuItem("เลือกชุดเสียง");
        foreach (var p in Packs.All)
        {
            bool isChecked = p.Category == "mouse" ? p.Id == e.SelectedMousePackId : p.Id == e.SelectedPackId;
            string id = p.Id;
            packsItem.DropDownItems.Add(MenuItem(p.Name, () =>
            {
                if (Packs.MouseIds.Contains(id)) e.SetMousePack(id); else e.SetPack(id);
                settings.Save(); PushState();
            }, checkable: true, isChecked: isChecked));
        }
        trayMenu.Items.Add(packsItem);

        trayMenu.Items.Add(new ToolStripSeparator());
        trayMenu.Items.Add(MenuItem("ฟังเสียงทั่วเครื่อง", () => { e.SetGlobalListen(!e.GlobalListenEnabled); settings.Save(); PushState(); }, true, e.GlobalListenEnabled));
        trayMenu.Items.Add(MenuItem("เล่นเสียงเมื่อกดค้าง", () => { e.SetPlayRepeat(!e.PlayRepeatOnHold); settings.Save(); PushState(); }, true, e.PlayRepeatOnHold));
        trayMenu.Items.Add(MenuItem("เสียงปุ่มพิเศษ (Modifier)", () => { e.SetPlaySpecial(!e.PlaySpecialKeys); settings.Save(); PushState(); }, true, e.PlaySpecialKeys));
        trayMenu.Items.Add(MenuItem("เสียงปล่อยปุ่ม (Release)", () => { e.SetPlayRelease(!e.PlayReleaseSounds); settings.Save(); PushState(); }, true, e.PlayReleaseSounds));

        trayMenu.Items.Add(new ToolStripSeparator());
        trayMenu.Items.Add(MenuItem("เริ่มทำงานเมื่อเปิดเครื่อง", () =>
        {
            bool on = !IsLaunchAtLoginEnabled();
            SetLaunchAtLogin(on);
        }, true, IsLaunchAtLoginEnabled()));
        trayMenu.Items.Add(MenuItem("เรียกใช้ในโหมดผู้ดูแลระบบ", () =>
        {
            if (!IsAdministrator()) RestartAsAdministrator();
        }, true, IsAdministrator()));

        trayMenu.Items.Add(new ToolStripSeparator());
        trayMenu.Items.Add(MenuItem("ตรวจหาอัปเดต", () => { ShowMainWindow(); updater.Check(true); PushState(); }));

        trayMenu.Items.Add(new ToolStripSeparator());
        trayMenu.Items.Add(MenuItem("ออกจาก Klaw", ExitApp));
    }

    private static bool IsAdministrator()
    {
        try { using var identity = WindowsIdentity.GetCurrent(); return new WindowsPrincipal(identity).IsInRole(WindowsBuiltInRole.Administrator); }
        catch { return false; }
    }

    private void RestartAsAdministrator()
    {
        if (IsAdministrator()) return;
        string? exe = Environment.ProcessPath;
        if (string.IsNullOrEmpty(exe)) return;
        try
        {
            var psi = new ProcessStartInfo(exe)
            {
                UseShellExecute = true,
                Verb = "runas",
                WorkingDirectory = AppContext.BaseDirectory,
            };
            Process.Start(psi);
        }
        catch { return; } // UAC declined
        ExitApp();
    }

    private const string RunKeyPath = @"Software\Microsoft\Windows\CurrentVersion\Run";

    private static bool IsLaunchAtLoginEnabled()
    {
        try
        {
            using var key = Registry.CurrentUser.OpenSubKey(RunKeyPath);
            return key?.GetValue("Klaw") is string s && s.Length > 0;
        }
        catch { return false; }
    }

    private static void SetLaunchAtLogin(bool on)
    {
        try
        {
            using var key = Registry.CurrentUser.CreateSubKey(RunKeyPath);
            if (key == null) return;
            if (on)
            {
                string? exe = Environment.ProcessPath;
                if (!string.IsNullOrEmpty(exe)) key.SetValue("Klaw", "\"" + exe + "\"");
            }
            else key.DeleteValue("Klaw", throwOnMissingValue: false);
        }
        catch { }
    }

    private void ExitApp()
    {
        if (exiting && IsDisposed) return;
        exiting = true;
        SaveWindowBounds();
        settings.Save();
        try { Close(); } catch { }
        Application.Exit();
    }

    protected override void OnFormClosing(FormClosingEventArgs e)
    {
        if (!exiting && e.CloseReason == CloseReason.UserClosing)
        {
            e.Cancel = true;
            HideToTray();
            return;
        }
        exiting = true;
        base.OnFormClosing(e);
    }

    protected override void OnFormClosed(FormClosedEventArgs e)
    {
        exiting = true;
        try { autoUpdateTimer.Stop(); autoUpdateTimer.Dispose(); } catch { }
        try { SaveWindowBounds(); settings.Save(); } catch { }
        try { hooks.Dispose(); } catch { }
        try { engine.Dispose(); } catch { }
        try { tray.Visible = false; tray.Dispose(); } catch { }
        try { trayMenu.Dispose(); } catch { }
        base.OnFormClosed(e);
    }
}
