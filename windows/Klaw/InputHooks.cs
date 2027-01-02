using System.Runtime.InteropServices;

namespace Klaw;

/// <summary>
/// Global keyboard and mouse listening via WH_KEYBOARD_LL / WH_MOUSE_LL.
/// Unlike macOS, Windows needs no Accessibility or Input Monitoring permission for this.
/// The hooks run on the UI thread (which pumps messages) and only enqueue audio voices.
/// </summary>
public sealed class InputHooks : IDisposable
{
    private const int WH_KEYBOARD_LL = 13;
    private const int WH_MOUSE_LL = 14;
    private const int WM_KEYDOWN = 0x0100, WM_KEYUP = 0x0101, WM_SYSKEYDOWN = 0x0104, WM_SYSKEYUP = 0x0105;
    private const int WM_LBUTTONDOWN = 0x0201, WM_LBUTTONUP = 0x0202, WM_RBUTTONDOWN = 0x0204, WM_RBUTTONUP = 0x0205;
    private const int WM_MBUTTONDOWN = 0x0207, WM_MBUTTONUP = 0x0208, WM_MOUSEWHEEL = 0x020A, WM_XBUTTONDOWN = 0x020B, WM_XBUTTONUP = 0x020C;

    private delegate IntPtr HookProc(int nCode, IntPtr wParam, IntPtr lParam);

    [StructLayout(LayoutKind.Sequential)]
    private struct KBDLLHOOKSTRUCT { public uint vkCode; public uint scanCode; public uint flags; public uint time; public IntPtr dwExtraInfo; }

    [StructLayout(LayoutKind.Sequential)]
    private struct POINT { public int x; public int y; }

    [StructLayout(LayoutKind.Sequential)]
    private struct MSLLHOOKSTRUCT { public POINT pt; public uint mouseData; public uint flags; public uint time; public IntPtr dwExtraInfo; }

    [DllImport("user32.dll", SetLastError = true)]
    private static extern IntPtr SetWindowsHookEx(int idHook, HookProc lpfn, IntPtr hMod, uint dwThreadId);
    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool UnhookWindowsHookEx(IntPtr hhk);
    [DllImport("user32.dll")]
    private static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern IntPtr GetModuleHandle(string? lpModuleName);
    [DllImport("user32.dll")]
    private static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint processId);

    private readonly AudioEngine engine;
    private readonly uint ownPid = (uint)Environment.ProcessId;
    private IntPtr kbHook = IntPtr.Zero, mouseHook = IntPtr.Zero;
    private HookProc? kbProc, mouseProc; // keep delegates alive
    private readonly HashSet<uint> downKeys = new();

    public bool Ready => kbHook != IntPtr.Zero;
    public bool MouseReady => mouseHook != IntPtr.Zero;

    public InputHooks(AudioEngine engine) { this.engine = engine; }

    /// <summary>Installs hooks if they are not installed yet. Must be called on the UI thread.</summary>
    public bool EnsureInstalled()
    {
        if (kbHook != IntPtr.Zero && mouseHook != IntPtr.Zero) return true;
        Restart();
        return Ready;
    }

    public void Restart()
    {
        Stop();
        try
        {
            IntPtr mod = GetModuleHandle(null);
            kbProc = KeyboardProc;
            mouseProc = MouseProc;
            kbHook = SetWindowsHookEx(WH_KEYBOARD_LL, kbProc, mod, 0);
            mouseHook = SetWindowsHookEx(WH_MOUSE_LL, mouseProc, mod, 0);
        }
        catch { }
        downKeys.Clear();
    }

    public void Stop()
    {
        try { if (kbHook != IntPtr.Zero) UnhookWindowsHookEx(kbHook); } catch { }
        try { if (mouseHook != IntPtr.Zero) UnhookWindowsHookEx(mouseHook); } catch { }
        kbHook = IntPtr.Zero;
        mouseHook = IntPtr.Zero;
        downKeys.Clear();
    }

    public void Dispose() => Stop();

    private bool ShouldHandle()
    {
        if (engine.GlobalListenEnabled) return true;
        // Local-only mode: behave like macOS local monitors — listen only while Klaw is the foreground app.
        IntPtr fg = GetForegroundWindow();
        if (fg == IntPtr.Zero) return false;
        GetWindowThreadProcessId(fg, out uint pid);
        return pid == ownPid;
    }

    // ---------------------------------------------------------------- keyboard

    private IntPtr KeyboardProc(int nCode, IntPtr wParam, IntPtr lParam)
    {
        if (nCode >= 0)
        {
            try
            {
                int msg = wParam.ToInt32();
                bool down = msg == WM_KEYDOWN || msg == WM_SYSKEYDOWN;
                bool up = msg == WM_KEYUP || msg == WM_SYSKEYUP;
                if (down || up)
                {
                    var info = Marshal.PtrToStructure<KBDLLHOOKSTRUCT>(lParam);
                    uint vk = info.vkCode;
                    if (down)
                    {
                        bool repeat = !downKeys.Add(vk);
                        if (!repeat || engine.PlayRepeatOnHold)
                        {
                            if (ShouldHandle()) HandleKey(vk, (int)info.scanCode, KeyAction.Press);
                        }
                    }
                    else
                    {
                        downKeys.Remove(vk);
                        if (ShouldHandle()) HandleKey(vk, (int)info.scanCode, KeyAction.Release);
                    }
                }
            }
            catch { /* never let a hook callback throw */ }
        }
        return CallNextHookEx(IntPtr.Zero, nCode, wParam, lParam);
    }

    private void HandleKey(uint vk, int scan, KeyAction action)
    {
        if (IsModifierVk(vk))
        {
            engine.Play(KeyKind.Modifier, action, ModifierName(vk));
            return;
        }
        KeyKind kind = KindFor(vk);
        engine.Play(kind, action, LabelFor(vk), scan);
    }

    private static bool IsModifierVk(uint vk) => vk switch
    {
        0x10 or 0x11 or 0x12 => true, // generic Shift / Control / Alt
        0xA0 or 0xA1 or 0xA2 or 0xA3 or 0xA4 or 0xA5 => true, // L/R Shift, Control, Alt
        0x5B or 0x5C => true, // L/R Windows key
        0x14 => true, // Caps Lock
        _ => false,
    };

    private static string ModifierName(uint vk) => vk switch
    {
        0x5B or 0x5C => "Command",
        0x10 or 0xA0 or 0xA1 => "Shift",
        0x12 or 0xA4 or 0xA5 => "Option",
        0x11 or 0xA2 or 0xA3 => "Control",
        0x14 => "CapsLock",
        _ => "Modifier",
    };

    private static KeyKind KindFor(uint vk)
    {
        if (vk == 0x20) return KeyKind.Space;
        if (vk == 0x0D) return KeyKind.Enter;      // Return / Numpad Enter
        if (vk == 0x08) return KeyKind.Backspace;  // Backspace
        if (IsModifierVk(vk)) return KeyKind.Modifier;
        if (vk >= 0x41 && vk <= 0x5A) return KeyKind.Letter; // A–Z
        if (vk >= 0x30 && vk <= 0x39) return KeyKind.Letter; // 0–9
        if (vk >= 0x60 && vk <= 0x69) return KeyKind.Letter; // numpad digits
        if (vk >= 0x70 && vk <= 0x87) return KeyKind.Letter; // F1–F24
        return KeyKind.Punct;
    }

    private static string LabelFor(uint vk)
    {
        if (vk == 0x20) return "Space";
        if (vk == 0x0D) return "Return";
        if (vk == 0x08) return "Delete";
        if (vk == 0x09) return "Tab";
        if (vk == 0x1B) return "Esc";
        if (vk >= 0x41 && vk <= 0x5A) return ((char)vk).ToString();
        if (vk >= 0x30 && vk <= 0x39) return ((char)vk).ToString();
        if (vk >= 0x70 && vk <= 0x87) return "F" + (vk - 0x6F);
        return vk switch
        {
            0x25 => "←", 0x26 => "↑", 0x27 => "→", 0x28 => "↓",
            0x2E => "Delete", 0x24 => "Home", 0x23 => "End", 0x21 => "PageUp", 0x22 => "PageDown",
            0x2D => "Insert", 0x2C => "PrintScreen", 0x90 => "NumLock", 0x91 => "ScrollLock",
            0xBA => ";", 0xBB => "=", 0xBC => ",", 0xBD => "-", 0xBE => ".", 0xBF => "/", 0xC0 => "`",
            0xDB => "[", 0xDC => "\\", 0xDD => "]", 0xDE => "'",
            _ => "Key",
        };
    }

    // ---------------------------------------------------------------- mouse

    private IntPtr MouseProc(int nCode, IntPtr wParam, IntPtr lParam)
    {
        if (nCode >= 0)
        {
            try
            {
                int msg = wParam.ToInt32();
                switch (msg)
                {
                    case WM_LBUTTONDOWN: if (ShouldHandle()) engine.PlayMouse(MouseKind.Left, KeyAction.Press); break;
                    case WM_LBUTTONUP: if (ShouldHandle()) engine.PlayMouse(MouseKind.Left, KeyAction.Release); break;
                    case WM_RBUTTONDOWN: if (ShouldHandle()) engine.PlayMouse(MouseKind.Right, KeyAction.Press); break;
                    case WM_RBUTTONUP: if (ShouldHandle()) engine.PlayMouse(MouseKind.Right, KeyAction.Release); break;
                    case WM_MBUTTONDOWN:
                    case WM_XBUTTONDOWN: if (ShouldHandle()) engine.PlayMouse(MouseKind.Other, KeyAction.Press); break;
                    case WM_MBUTTONUP:
                    case WM_XBUTTONUP: if (ShouldHandle()) engine.PlayMouse(MouseKind.Other, KeyAction.Release); break;
                    case WM_MOUSEWHEEL:
                        if (ShouldHandle())
                        {
                            var info = Marshal.PtrToStructure<MSLLHOOKSTRUCT>(lParam);
                            short delta = (short)((info.mouseData >> 16) & 0xFFFF);
                            engine.PlayMouse(delta > 0 ? MouseKind.WheelUp : MouseKind.WheelDown, KeyAction.Press);
                        }
                        break;
                }
            }
            catch { }
        }
        return CallNextHookEx(IntPtr.Zero, nCode, wParam, lParam);
    }
}
