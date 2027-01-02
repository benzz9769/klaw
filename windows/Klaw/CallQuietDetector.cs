using System.Diagnostics;
using Microsoft.Win32;
using NAudio.CoreAudioApi;
using NAudio.CoreAudioApi.Interfaces;

namespace Klaw;

/// <summary>
/// Detects voice calls / microphone use on Windows without requesting microphone permission.
/// Signals (any one is enough):
///  1. Windows microphone privacy store (CapabilityAccessManager) says an app is using the mic right now (LastUsedTimeStop == 0).
///  2. Any other process has an active capture session on an active capture endpoint (WASAPI session enumeration).
///  3. A dedicated phone / video-call app (Teams, Zoom, Skype, Webex, Phone, FaceTime…) is actively playing or recording audio
///     — this also covers an incoming ring before the microphone opens.
/// Klaw only plays output, so its own clicks never satisfy any of these checks.
/// </summary>
public static class CallQuietDetector
{
    private static readonly HashSet<string> CallAppProcesses = new(StringComparer.OrdinalIgnoreCase)
    {
        "ms-teams", "Teams", "zoom", "Zoom", "Skype", "skype", "webex", "webexmta", "atmgr",
        "PhoneExperienceHost", "YourPhone", "FaceTime", "FaceTimeNotification", "avconferenced",
    };

    private const string MicStorePath = @"Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone";

    public static bool IsCallActive()
    {
        try { if (MicInUseByRegistry()) return true; } catch { }
        try
        {
            using var enumerator = new MMDeviceEnumerator();
            if (OtherProcessCapturingAudio(enumerator)) return true;
            if (CallAppIsRunningAudio(enumerator)) return true;
        }
        catch { }
        return false;
    }

    // 1. Windows 10/11 microphone-in-use indicator (no permission required).
    private static bool MicInUseByRegistry()
    {
        using var mic = Registry.CurrentUser.OpenSubKey(MicStorePath);
        if (mic == null) return false;
        if (KeyIsActive(mic)) return true;
        using var nonPackaged = mic.OpenSubKey("NonPackaged");
        if (nonPackaged == null) return false;
        foreach (var name in nonPackaged.GetSubKeyNames())
        {
            try
            {
                using var sub = nonPackaged.OpenSubKey(name);
                if (KeyIsActive(sub)) return true;
            }
            catch { }
        }
        return false;
    }

    private static bool KeyIsActive(RegistryKey? key)
    {
        if (key == null) return false;
        object? v = key.GetValue("LastUsedTimeStop");
        if (v == null) return false;
        try
        {
            long stop = v switch
            {
                long l => l,
                int i => i,
                uint u => u,
                byte[] b when b.Length >= 8 => BitConverter.ToInt64(b, 0),
                byte[] b when b.Length >= 4 => BitConverter.ToInt32(b, 0),
                _ => 1,
            };
            return stop == 0;
        }
        catch { return false; }
    }

    // 2. Active capture sessions from any other process.
    private static bool OtherProcessCapturingAudio(MMDeviceEnumerator enumerator)
    {
        int own = Environment.ProcessId;
        var devices = enumerator.EnumerateAudioEndPoints(DataFlow.Capture, DeviceState.Active);
        try
        {
            foreach (var device in devices)
            {
                try
                {
                    var sessions = device.AudioSessionManager.Sessions;
                    if (sessions == null) continue;
                    for (int i = 0; i < sessions.Count; i++)
                    {
                        AudioSessionControl session;
                        try { session = sessions[i]; } catch { continue; }
                        if (session == null) continue;
                        if (session.State != AudioSessionState.AudioSessionStateActive) continue;
                        uint pid;
                        try { pid = session.GetProcessID; } catch { continue; }
                        if (pid == 0 || pid == own) continue;
                        return true;
                    }
                }
                catch { }
                finally { try { device.Dispose(); } catch { } }
            }
        }
        catch { }
        return false;
    }

    // 3. Dedicated call app actively using audio (ring / connected call).
    private static bool CallAppIsRunningAudio(MMDeviceEnumerator enumerator)
    {
        int own = Environment.ProcessId;
        var devices = enumerator.EnumerateAudioEndPoints(DataFlow.Render, DeviceState.Active);
        try
        {
            foreach (var device in devices)
            {
                try
                {
                    var sessions = device.AudioSessionManager.Sessions;
                    if (sessions == null) continue;
                    for (int i = 0; i < sessions.Count; i++)
                    {
                        AudioSessionControl session;
                        try { session = sessions[i]; } catch { continue; }
                        if (session == null || session.State != AudioSessionState.AudioSessionStateActive) continue;
                        uint pid;
                        try { pid = session.GetProcessID; } catch { continue; }
                        if (pid == 0 || pid == own) continue;
                        string name = ProcessName(pid);
                        if (name.Length > 0 && CallAppProcesses.Contains(name)) return true;
                    }
                }
                catch { }
                finally { try { device.Dispose(); } catch { } }
            }
        }
        catch { }
        return false;
    }

    private static readonly Dictionary<uint, (string Name, long Stamp)> ProcessCache = new();
    private static string ProcessName(uint pid)
    {
        long now = Environment.TickCount64;
        lock (ProcessCache)
        {
            if (ProcessCache.TryGetValue(pid, out var cached) && now - cached.Stamp < 4000) return cached.Name;
        }
        string name = string.Empty;
        try { using var p = Process.GetProcessById((int)pid); name = p.ProcessName; } catch { }
        lock (ProcessCache)
        {
            if (ProcessCache.Count > 256) ProcessCache.Clear();
            ProcessCache[pid] = (name, now);
        }
        return name;
    }
}
