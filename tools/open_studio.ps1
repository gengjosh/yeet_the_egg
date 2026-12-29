<#
Opens Roblox Studio (or Blender) without covering the main monitor or taking focus.

  tools\open_studio.ps1                          open Studio, or reuse the window already open
  tools\open_studio.ps1 -File C:\full\copy.rbxlx open Studio on a place file
  tools\open_studio.ps1 -Extra -File C:\full\other_copy.rbxlx   open one more window, for testing
  tools\open_studio.ps1 -App Blender             open Blender (add -File for a .blend or .py)
  tools\open_studio.ps1 -Status                  show monitors, League, Studio and the focus log

A hidden watcher keeps running until Studio and Blender are both closed. It puts each new window
of theirs on the second monitor, or minimizes it if there is only one monitor. It changes
only windows of those two programs. It never sends keyboard or mouse input, and never opens, moves
or activates a League window.
#>
param(
    [string]$File = '',
    [ValidateSet('Studio', 'Blender')][string]$App = 'Studio',
    [switch]$Extra,          # one more Studio window beside the open one
    [ValidateRange(1, 4)][int]$Max = 2, # up to 4 only after the user says they are done playing
    [switch]$Status,
    [switch]$Watch,          # internal: the hidden watcher
    [string]$Exe = '',       # internal
    [string]$WatchName = ''  # internal: extra process name, for testing the script itself
)
$ErrorActionPreference = 'Stop'
$log = Join-Path $env:TEMP 'open_studio_focus.log'
$names = @('RobloxStudioBeta', 'RobloxStudioInstaller', 'RobloxStudioLauncherBeta', 'blender')
if ($WatchName) { $names += $WatchName }

Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

public static class QuietWindows {
    public struct RECT { public int L, T, R, B; }
    public struct POINT { public int X, Y; }
    [StructLayout(LayoutKind.Sequential)] struct MONITORINFO { public int Size; public RECT Monitor, Work; public uint Flags; }
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct STARTUPINFO {
        public int cb; public string a, b, c; public int x, y, w, h, cx, cy, fill, flags;
        public short show, r2; public IntPtr r3, i, o, e;
    }
    struct PROCINFO { public IntPtr process, thread; public int pid, tid; }
    delegate bool EnumProc(IntPtr h, IntPtr p);
    delegate bool MonProc(IntPtr m, IntPtr dc, IntPtr r, IntPtr p);

    [DllImport("user32")] static extern bool EnumWindows(EnumProc cb, IntPtr p);
    [DllImport("user32")] static extern bool EnumDisplayMonitors(IntPtr dc, IntPtr clip, MonProc cb, IntPtr p);
    [DllImport("user32")] static extern bool GetMonitorInfo(IntPtr m, ref MONITORINFO i);
    [DllImport("user32")] static extern IntPtr MonitorFromWindow(IntPtr h, int flags);
    [DllImport("user32")] static extern int GetWindowThreadProcessId(IntPtr h, out int pid);
    [DllImport("user32")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32")] static extern IntPtr WindowFromPoint(POINT p);
    [DllImport("user32")] static extern bool GetCursorPos(out POINT p);
    [DllImport("user32")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32")] static extern bool IsZoomed(IntPtr h);
    [DllImport("user32")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32")] static extern IntPtr GetWindow(IntPtr h, int cmd);
    [DllImport("user32")] static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32")] static extern bool ShowWindowAsync(IntPtr h, int cmd);
    [DllImport("user32")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int hh, uint f);
    [DllImport("user32")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr c);
    [DllImport("kernel32")] static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern bool CreateProcess(string app, StringBuilder cmd, IntPtr pa, IntPtr ta, bool inherit,
        uint flags, IntPtr env, string dir, ref STARTUPINFO si, out PROCINFO pi);

    const int SW_MAXIMIZE = 3, SW_SHOWNOACTIVATE = 4, SW_MINIMIZE = 6, SW_SHOWMINNOACTIVE = 7;
    const uint NOSIZE = 1, NOZORDER = 4, NOACTIVATE = 0x10, ASYNC = 0x4000;
    const uint CREATE_NO_WINDOW = 0x08000000;

    class Win { public DateTime Seen; public int Moves; public bool Maximized, Restore; }
    static string log;
    static void Log(string s) {
        try { File.AppendAllText(log, DateTime.Now.ToString("HH:mm:ss.fff") + " " + s + "\r\n"); } catch (IOException) { }
    }

    // Start a program with "show minimized, do not activate" as its first window state.
    public static int Start(string exe, string args, bool noConsole) {
        var si = new STARTUPINFO(); si.cb = Marshal.SizeOf(typeof(STARTUPINFO));
        si.flags = 1; si.show = SW_SHOWMINNOACTIVE;
        PROCINFO pi;
        if (!CreateProcess(exe, new StringBuilder("\"" + exe + "\" " + args), IntPtr.Zero, IntPtr.Zero, false,
            noConsole ? CREATE_NO_WINDOW : 0, IntPtr.Zero, null, ref si, out pi))
            throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
        CloseHandle(pi.process); CloseHandle(pi.thread);
        return pi.pid;
    }

    static MONITORINFO Info(IntPtr m) {
        var i = new MONITORINFO(); i.Size = Marshal.SizeOf(typeof(MONITORINFO)); GetMonitorInfo(m, ref i); return i;
    }
    // Work area of the largest non-primary monitor; false if there is only one monitor.
    public static bool Second(out RECT work) {
        var best = new RECT(); long area = 0;
        EnumDisplayMonitors(IntPtr.Zero, IntPtr.Zero, delegate(IntPtr m, IntPtr dc, IntPtr r, IntPtr p) {
            var i = Info(m); long a = (long)(i.Work.R - i.Work.L) * (i.Work.B - i.Work.T);
            if ((i.Flags & 1) == 0 && a > area) { area = a; best = i.Work; }
            return true;
        }, IntPtr.Zero);
        work = best; return area > 0;
    }
    static bool OnPrimary(IntPtr h) { return (Info(MonitorFromWindow(h, 2)).Flags & 1) != 0; }
    static int Pid(IntPtr h) { int p; GetWindowThreadProcessId(h, out p); return p; }

    static HashSet<int> Pids(string[] names) {
        var s = new HashSet<int>();
        foreach (var n in names) foreach (var p in Process.GetProcessesByName(n)) { s.Add(p.Id); p.Dispose(); }
        return s;
    }

    static void Place(IntPtr h, Win w) {
        int style = GetWindowLong(h, -16);
        bool caption = (style & 0xC00000) == 0xC00000;
        IntPtr owner = GetWindow(h, 4);
        bool main = owner == IntPtr.Zero && caption && (style & 0x10000) != 0;
        RECT work;
        if (!Second(out work)) {
            if (IsIconic(h) || w.Moves > 0) return;
            w.Moves++;
            if ((style & 0x20000) != 0) ShowWindowAsync(h, SW_SHOWMINNOACTIVE);
            else SetWindowPos(h, (IntPtr)1, 0, 0, 0, 0, NOSIZE | 2 | NOACTIVATE | ASYNC);
            Log("one monitor: minimized a window");
            return;
        }
        // The user moved Studio to the main monitor: leave its popups with it.
        if (owner != IntPtr.Zero && OnPrimary(owner)) return;
        if (IsIconic(h)) { if (main && !w.Maximized) ShowWindowAsync(h, SW_SHOWNOACTIVATE); return; }
        if (OnPrimary(h)) {
            if (w.Moves >= 10) return;
            w.Moves++;
            RECT r; GetWindowRect(h, out r);
            int ww = Math.Min(r.R - r.L, work.R - work.L), hh = Math.Min(r.B - r.T, work.B - work.T);
            SetWindowPos(h, IntPtr.Zero, work.L + (work.R - work.L - ww) / 2, work.T + (work.B - work.T - hh) / 2,
                ww, hh, NOZORDER | NOACTIVATE | ASYNC);
            w.Maximized = false;
            Log("moved a " + (main ? "main window" : "popup") + " to the second monitor");
        } else if (main && !w.Maximized) {
            w.Maximized = true;
            if (!IsZoomed(h)) { ShowWindowAsync(h, SW_MAXIMIZE); Log("maximized on the second monitor"); }
        }
    }

    public static void Watch(string[] names, string logPath) {
        log = logPath;
        SetThreadDpiAwarenessContext((IntPtr)(-4));
        var wins = new Dictionary<IntPtr, Win>();
        var pids = Pids(names); DateTime lastScan = DateTime.UtcNow, lastAlive = lastScan;
        bool had = false, asked = false; DateTime since = lastScan, gaveBack = DateTime.MinValue;
        while (true) {
            var now = DateTime.UtcNow;
            if ((now - lastScan).TotalMilliseconds > 400) {
                pids = Pids(names); lastScan = now;
                if (pids.Count > 0) lastAlive = now;
                else if ((now - lastAlive).TotalSeconds > 30) { Log("closed: watcher stopped"); return; }
            }
            // Check focus before placing windows, so the log shows who caused a change.
            IntPtr fg = GetForegroundWindow();
            bool has = fg != IntPtr.Zero && pids.Contains(Pid(fg));
            if (has != had) {
                if (has) { since = now; asked = false; Log("FOCUS TAKEN by Studio or Blender"); }
                else Log("focus released after " + (int)(now - since).TotalMilliseconds + " ms");
                had = has;
            }
            // Give focus back once each time it is taken: loading, playtests and popups all take it.
            // Not when the pointer is on Studio (the user clicked it), and not when it comes back within
            // 3 s (the user insists, with Alt+Tab).
            // Minimizing makes Windows return focus to the window used before; no other program is touched.
            // This comes before placing windows, because placing can wait on Studio while it loads.
            if (has && !asked) {
                asked = true;
                POINT c; GetCursorPos(out c);
                if ((now - gaveBack).TotalSeconds > 3 && !pids.Contains(Pid(WindowFromPoint(c)))) {
                    Win f;
                    if (!wins.TryGetValue(fg, out f)) wins[fg] = f = new Win { Seen = now };
                    f.Restore = true; gaveBack = now;
                    Log("giving focus back");
                    ShowWindowAsync(fg, SW_MINIMIZE);
                    Thread.Sleep(100);
                    continue;
                }
                Log("left alone: the pointer is on Studio, or it was chosen again");
            }
            var live = new HashSet<IntPtr>();
            EnumWindows(delegate(IntPtr h, IntPtr p) {
                if (!pids.Contains(Pid(h)) || !IsWindowVisible(h)) return true;
                live.Add(h);
                Win w;
                if (!wins.TryGetValue(h, out w)) wins[h] = w = new Win { Seen = now };
                if (w.Restore) { w.Restore = false; ShowWindowAsync(h, SW_SHOWNOACTIVATE); return true; }
                // Only new windows are placed; after 20 s the user can move them freely.
                if ((now - w.Seen).TotalSeconds < 20) Place(h, w);
                return true;
            }, IntPtr.Zero);
            foreach (var h in new List<IntPtr>(wins.Keys)) if (!live.Contains(h)) wins.Remove(h);

            Thread.Sleep(30);
        }
    }
}
'@

function Test-Watcher {
    $m = $null
    $open = [Threading.Mutex]::TryOpenExisting('Local\YeetOpenStudioWatcher', [ref]$m)
    if ($m) { $m.Dispose() }
    $open
}

if ($Watch) {
    $created = $false
    $mutex = New-Object Threading.Mutex($true, 'Local\YeetOpenStudioWatcher', [ref]$created)
    if ($created) { [QuietWindows]::Watch($names, $log) }
    exit
}

$running = @(Get-Process -Name $(if ($App -eq 'Studio') { 'RobloxStudioBeta' } else { 'blender' }) -ErrorAction SilentlyContinue)
$league = @(Get-Process -Name 'League*' -ErrorAction SilentlyContinue).Count -gt 0
$work = New-Object QuietWindows+RECT
$second = [QuietWindows]::Second([ref]$work)
"Second monitor: $(if ($second) { "yes, at $($work.L),$($work.T)" } else { 'no, windows start minimized' })"
"League running: $(if ($league) { 'YES - no mouse or keyboard control, nothing that needs focus' } else { 'no' })"
"$App windows open: $($running.Count)"
$os = Get-CimInstance Win32_OperatingSystem
$freeGB = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
"Free memory: $freeGB GB"
if ($Status) {
    "Watcher running: $(Test-Watcher)"
    if (Test-Path $log) { Get-Content $log -Tail 40 }
    exit
}

if (-not (Test-Watcher)) {
    Set-Content $log "$(Get-Date -Format 'HH:mm:ss.fff') watcher starting"
    $ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    $a = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Watch"
    if ($WatchName) { $a += " -WatchName $WatchName" }
    [void][QuietWindows]::Start($ps, $a, $true)
    for ($i = 0; $i -lt 100 -and -not (Test-Watcher); $i++) { Start-Sleep -Milliseconds 100 }
    if (-not (Test-Watcher)) { throw 'The watcher did not start, so nothing was opened.' }
}

if ($Extra -and $running.Count -gt 0) {
    if ($running.Count -ge $Max) { throw "$($running.Count) windows are open already; the limit is $Max." }
    if ($freeGB -lt 5) { throw "Only $freeGB GB of memory is free. Stay with the open window." }
    if (-not $File) { throw 'An extra window needs its own copy of the place: -File <copy>.' }
    if (Test-Path "$File.lock") { throw 'That file is open in another window. Make a separate copy.' }
}
if ($running.Count -gt 0 -and -not $Extra) {
    "Reusing the open $App window. To open another place in it, use the Studio connection (close_place, open_place)."
    exit
}
if (-not $Exe) {
    $where = if ($App -eq 'Studio') { "$env:LOCALAPPDATA\Roblox\Versions\*\RobloxStudioBeta.exe" }
             else { "$env:ProgramFiles\Blender Foundation\*\blender.exe" }
    $Exe = Get-ChildItem $where -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending |
        Select-Object -First 1 -ExpandProperty FullName
    if (-not $Exe) { throw "$App was not found." }
}
$arg = ''
if ($File) {
    $full = (Resolve-Path $File).Path
    $arg = if ($full -like '*.py') { "--python `"$full`"" } else { "`"$full`"" }
}
"Started $App, process $([QuietWindows]::Start($Exe, $arg, $false))"
