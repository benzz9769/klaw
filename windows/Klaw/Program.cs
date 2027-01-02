using System.Runtime.InteropServices;

namespace Klaw;

internal static class Program
{
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern uint RegisterWindowMessage(string lpString);
    [DllImport("user32.dll")]
    private static extern bool PostMessage(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam);

    // Broadcast message used by a second launch to bring the running window back from the tray.
    public static readonly uint ShowMessage = RegisterWindowMessage("KlawShowMainWindow_7C1D4E2A");

    [STAThread]
    private static int Main(string[] args)
    {
        if (args.Length > 0 && string.Equals(args[0], "--selftest", StringComparison.OrdinalIgnoreCase))
        {
            string outPath = args.Length > 1 ? args[1] : Path.Combine(Path.GetTempPath(), "klaw-selftest.txt");
            return SelfTest.Run(outPath);
        }

        // --smoke <report.txt> [seconds]: launches the real UI (WebView2 + shim + hooks + engine), verifies it end-to-end and exits.
        string? smokeOut = null;
        int smokeSeconds = 10;
        if (args.Length > 0 && string.Equals(args[0], "--smoke", StringComparison.OrdinalIgnoreCase))
        {
            smokeOut = args.Length > 1 ? args[1] : Path.Combine(Path.GetTempPath(), "klaw-smoke.txt");
            if (args.Length > 2) int.TryParse(args[2], out smokeSeconds);
            smokeSeconds = Math.Clamp(smokeSeconds, 4, 60);
        }

        bool createdNew;
        using var mutex = new Mutex(true, @"Local\KlawSingleInstance_7C1D4E2A", out createdNew);
        if (!createdNew && ShowMessage != 0)
        {
            PostMessage((IntPtr)0xFFFF, ShowMessage, IntPtr.Zero, IntPtr.Zero);
            return 0;
        }

        try { Application.SetHighDpiMode(HighDpiMode.PerMonitorV2); } catch { }
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        var form = new MainForm(smokeOut, smokeSeconds);
        Application.Run(form);
        return form.SmokeExitCode;
    }
}
