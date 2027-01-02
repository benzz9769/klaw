using System.Diagnostics;
using System.IO.Compression;
using System.Net.Http;
using System.Reflection;
using System.Text.Json;

namespace Klaw;

/// <summary>Checks GitHub Releases for benzz9769/klaw and installs Klaw-win-x64.zip (mirrors Sources/Updater.swift).</summary>
public sealed class Updater
{
    public const string Owner = "benzz9769";
    public const string Repo = "klaw";
    public const string AssetName = "Klaw-win-x64.zip";

    public enum Phase { idle, checking, upToDate, available, downloading, installing, failed }

    private static readonly HttpClient Http = CreateClient();

    public Phase CurrentPhase { get; private set; } = Phase.idle;
    public string Message { get; private set; } = string.Empty;
    public string LatestVersion { get; private set; } = string.Empty;
    public string? DownloadUrl { get; private set; }
    public string? ReleaseHtmlUrl { get; private set; }
    public event Action? OnChange;
    public event Action? OnRequestExit;

    public static string CurrentVersion { get; } = ReadVersion();

    private static string ReadVersion()
    {
        var v = Assembly.GetExecutingAssembly().GetName().Version ?? new Version(3, 2, 0);
        return new Version(v.Major, v.Minor, Math.Max(0, v.Build)).ToString();
    }

    private static HttpClient CreateClient()
    {
        var c = new HttpClient { Timeout = TimeSpan.FromSeconds(30) };
        // Read directly from the assembly: static field initializers run in textual order,
        // so CurrentVersion is not yet assigned when Http is created.
        c.DefaultRequestHeaders.UserAgent.ParseAdd("Klaw-Windows/" + ReadVersion());
        c.DefaultRequestHeaders.Accept.ParseAdd("application/vnd.github+json");
        return c;
    }

    private void Set(Phase phase, string message)
    {
        CurrentPhase = phase;
        Message = message;
        OnChange?.Invoke();
    }

    public void Check(bool userInitiated)
    {
        if (CurrentPhase == Phase.checking || CurrentPhase == Phase.downloading || CurrentPhase == Phase.installing) return;
        Set(Phase.checking, "กำลังตรวจหาอัปเดต…");
        Task.Run(async () =>
        {
            try
            {
                using var req = new HttpRequestMessage(HttpMethod.Get, $"https://api.github.com/repos/{Owner}/{Repo}/releases/latest");
                using var resp = await Http.SendAsync(req).ConfigureAwait(false);
                int code = (int)resp.StatusCode;
                if (code == 403) { Set(Phase.failed, "GitHub จำกัดการเรียกชั่วคราว ลองใหม่ภายหลัง"); return; }
                if (code == 404) { Set(Phase.failed, "ไม่พบรีลีสของ benzz9769/klaw"); return; }
                if (code != 200) { Set(Phase.failed, $"GitHub ตอบกลับรหัส {code}"); return; }
                string body = await resp.Content.ReadAsStringAsync().ConfigureAwait(false);
                using var doc = JsonDocument.Parse(body);
                var root = doc.RootElement;
                string tag = root.TryGetProperty("tag_name", out var t) && t.ValueKind == JsonValueKind.String ? t.GetString() ?? "" : "";
                string remote = Normalize(tag);
                LatestVersion = remote;
                ReleaseHtmlUrl = root.TryGetProperty("html_url", out var h) && h.ValueKind == JsonValueKind.String ? h.GetString() : null;
                DownloadUrl = null;
                if (root.TryGetProperty("assets", out var assets) && assets.ValueKind == JsonValueKind.Array)
                {
                    foreach (var a in assets.EnumerateArray())
                    {
                        string name = a.TryGetProperty("name", out var n) && n.ValueKind == JsonValueKind.String ? n.GetString() ?? "" : "";
                        if (name == AssetName && a.TryGetProperty("browser_download_url", out var u) && u.ValueKind == JsonValueKind.String)
                        {
                            DownloadUrl = u.GetString();
                            break;
                        }
                    }
                }
                if (remote.Length == 0) { Set(Phase.failed, "รีลีสล่าสุดไม่มีหมายเลขเวอร์ชัน"); return; }
                if (Compare(remote, CurrentVersion) <= 0) { Set(Phase.upToDate, $"ใช้เวอร์ชันล่าสุดอยู่แล้ว ({CurrentVersion})"); return; }
                if (DownloadUrl == null) { Set(Phase.failed, $"พบเวอร์ชัน {remote} แต่รีลีสไม่มีไฟล์ {AssetName}"); return; }
                Set(Phase.available, $"มีเวอร์ชันใหม่ {remote} พร้อมติดตั้ง");
            }
            catch (Exception ex)
            {
                Set(Phase.failed, "ตรวจหาอัปเดตไม่สำเร็จ: " + ex.Message);
            }
        });
    }

    public void InstallAvailableUpdate()
    {
        string? url = DownloadUrl;
        if (string.IsNullOrEmpty(url))
        {
            Set(Phase.failed, "ยังไม่มีไฟล์อัปเดตให้ติดตั้ง กดตรวจหาอัปเดตก่อน");
            return;
        }
        string version = LatestVersion;
        Set(Phase.downloading, $"กำลังดาวน์โหลด Klaw {version}…");
        Task.Run(async () =>
        {
            string workDir = Path.Combine(Path.GetTempPath(), "KlawUpdate");
            string zipPath = Path.Combine(workDir, AssetName);
            try
            {
                Directory.CreateDirectory(workDir);
                if (File.Exists(zipPath)) File.Delete(zipPath);
                using (var req = new HttpRequestMessage(HttpMethod.Get, url))
                using (var resp = await Http.SendAsync(req, HttpCompletionOption.ResponseHeadersRead).ConfigureAwait(false))
                {
                    if (!resp.IsSuccessStatusCode)
                    {
                        Set(Phase.failed, $"ดาวน์โหลดไม่สำเร็จ (รหัส {(int)resp.StatusCode})");
                        return;
                    }
                    using var fs = new FileStream(zipPath, FileMode.Create, FileAccess.Write, FileShare.None);
                    await resp.Content.CopyToAsync(fs).ConfigureAwait(false);
                }
                // Sanity check: the archive must contain Klaw.exe before we replace anything.
                using (var zip = ZipFile.OpenRead(zipPath))
                {
                    bool hasExe = zip.Entries.Any(e => string.Equals(e.Name, "Klaw.exe", StringComparison.OrdinalIgnoreCase));
                    if (!hasExe) { Set(Phase.failed, "ไฟล์อัปเดตไม่ถูกต้อง (ไม่พบ Klaw.exe)"); return; }
                }
                Set(Phase.installing, "กำลังติดตั้งและจะเปิดใหม่…");
                string installDir = AppContext.BaseDirectory.TrimEnd(Path.DirectorySeparatorChar);
                string script = Path.Combine(workDir, "apply-update.ps1");
                File.WriteAllText(script, ApplyScript);
                var psi = new ProcessStartInfo("powershell.exe")
                {
                    UseShellExecute = false,
                    CreateNoWindow = true,
                    WindowStyle = ProcessWindowStyle.Hidden,
                };
                psi.ArgumentList.Add("-NoProfile");
                psi.ArgumentList.Add("-ExecutionPolicy");
                psi.ArgumentList.Add("Bypass");
                psi.ArgumentList.Add("-WindowStyle");
                psi.ArgumentList.Add("Hidden");
                psi.ArgumentList.Add("-File");
                psi.ArgumentList.Add(script);
                psi.ArgumentList.Add(Environment.ProcessId.ToString());
                psi.ArgumentList.Add(zipPath);
                psi.ArgumentList.Add(installDir);
                psi.ArgumentList.Add("Klaw.exe");
                Process.Start(psi);
                OnRequestExit?.Invoke();
            }
            catch (Exception ex)
            {
                Set(Phase.failed, "ติดตั้งไม่สำเร็จ: " + ex.Message);
            }
        });
    }

    public void OpenReleasePage()
    {
        string url = !string.IsNullOrEmpty(ReleaseHtmlUrl)
            ? ReleaseHtmlUrl!
            : string.IsNullOrEmpty(LatestVersion)
                ? $"https://github.com/{Owner}/{Repo}/releases/latest"
                : $"https://github.com/{Owner}/{Repo}/releases/tag/v{LatestVersion}";
        try { Process.Start(new ProcessStartInfo(url) { UseShellExecute = true }); } catch { }
    }

    /// <summary>Strips a leading v/V and returns a comparable Version, or an empty Version(0,0,0).</summary>
    public static Version ParseVersion(string tag)
    {
        string s = Normalize(tag);
        var v = new Version(0, 0, 0);
        if (s.Length == 0) return v;
        var parts = s.Split('.', '-');
        int[] nums = new int[3];
        for (int i = 0; i < 3 && i < parts.Length; i++) int.TryParse(parts[i], out nums[i]);
        return new Version(nums[0], nums[1], nums[2]);
    }

    public static string Normalize(string tag)
    {
        string s = (tag ?? "").Trim();
        if (s.StartsWith("v", StringComparison.OrdinalIgnoreCase)) s = s[1..];
        return s;
    }

    public static int Compare(string remote, string local) => ParseVersion(remote).CompareTo(ParseVersion(local));

    // Waits for Klaw to exit, unpacks the downloaded zip over the install folder, then relaunches.
    private const string ApplyScript = """
param([int]$TargetPid, [string]$ZipPath, [string]$InstallDir, [string]$ExeName)
$ErrorActionPreference = 'Stop'
$logDir = Join-Path $env:TEMP 'KlawUpdate'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$log = Join-Path $logDir 'apply.log'
try {
  try { Wait-Process -Id $TargetPid -Timeout 30 -ErrorAction SilentlyContinue } catch {}
  Start-Sleep -Milliseconds 700
  $stage = Join-Path $env:TEMP ('KlawStage-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $stage -Force | Out-Null
  Expand-Archive -Path $ZipPath -DestinationPath $stage -Force
  $src = $stage
  if (-not (Test-Path (Join-Path $src $ExeName))) {
    $sub = Get-ChildItem -Path $stage -Directory | Select-Object -First 1
    if ($sub) { $src = $sub.FullName }
  }
  Get-ChildItem -Path $src -Force | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination $InstallDir -Recurse -Force
  }
  Remove-Item -Path $stage -Recurse -Force -ErrorAction SilentlyContinue
  Remove-Item -Path $ZipPath -Force -ErrorAction SilentlyContinue
  "OK $(Get-Date -Format o)" | Out-File -FilePath $log -Encoding utf8
  Start-Process -FilePath (Join-Path $InstallDir $ExeName) -WorkingDirectory $InstallDir
} catch {
  "ERR $($_.Exception.Message)" | Out-File -FilePath $log -Encoding utf8
  try { Start-Process -FilePath (Join-Path $InstallDir $ExeName) -WorkingDirectory $InstallDir } catch {}
}
""";
}
