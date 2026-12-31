# lib/simui.ps1 - drive the simulator's menus and dialogs with Win32 messages.
#
# macOS needs AppleScript, Accessibility permission and window focus for this. Windows
# menus and standard controls accept messages from any program running as the same user,
# so nothing here moves the mouse, types keys, or needs the window in front.
# Dot-source after common.ps1.

if (-not ('CiqWin' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

public static class CiqWin {
    delegate bool EnumProc(IntPtr hwnd, IntPtr lparam);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr parent, EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int max);
    [DllImport("user32.dll")] public static extern IntPtr GetMenu(IntPtr h);
    [DllImport("user32.dll")] public static extern IntPtr GetSubMenu(IntPtr m, int pos);
    [DllImport("user32.dll")] public static extern int GetMenuItemCount(IntPtr m);
    [DllImport("user32.dll")] public static extern uint GetMenuItemID(IntPtr m, int pos);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetMenuString(IntPtr m, uint item, StringBuilder s, int max, uint flags);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern int GetDlgCtrlID(IntPtr h);
    [DllImport("user32.dll")] static extern IntPtr GetParent(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern IntPtr SendMessageTimeout(IntPtr h, uint msg, IntPtr w, IntPtr l, uint flags, uint ms, out IntPtr result);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern IntPtr SendMessageTimeout(IntPtr h, uint msg, IntPtr w, string l, uint flags, uint ms, out IntPtr result);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern IntPtr SendMessageTimeout(IntPtr h, uint msg, IntPtr w, StringBuilder l, uint flags, uint ms, out IntPtr result);

    // Every send has a timeout, so a hung simulator cannot hang the script.
    const uint ABORT_IF_HUNG = 2, MS = 3000;

    public static IntPtr[] TopWindows(uint pid) {
        var list = new List<IntPtr>();
        EnumWindows(delegate(IntPtr h, IntPtr l) {
            uint p; GetWindowThreadProcessId(h, out p);
            if (p == pid && IsWindowVisible(h)) list.Add(h);
            return true;
        }, IntPtr.Zero);
        return list.ToArray();
    }
    public static IntPtr[] Children(IntPtr parent) {
        var list = new List<IntPtr>();
        EnumChildWindows(parent, delegate(IntPtr h, IntPtr l) {
            if (IsWindowVisible(h)) list.Add(h);
            return true;
        }, IntPtr.Zero);
        return list.ToArray();
    }
    public static string ClassOf(IntPtr h) { var s = new StringBuilder(256); GetClassName(h, s, 256); return s.ToString(); }
    // Results are 32-bit: without the cast, 'not found' (-1) can arrive as 4294967295.
    public static long Send(IntPtr h, uint msg, long w, long l) {
        IntPtr r; SendMessageTimeout(h, msg, new IntPtr(w), new IntPtr(l), ABORT_IF_HUNG, MS, out r); return unchecked((int)r.ToInt64());
    }
    public static long SendText(IntPtr h, uint msg, long w, string text) {
        IntPtr r; SendMessageTimeout(h, msg, new IntPtr(w), text, ABORT_IF_HUNG, MS, out r); return unchecked((int)r.ToInt64());
    }
    public static string TextOf(IntPtr h) {
        var s = new StringBuilder(1024); IntPtr r;
        SendMessageTimeout(h, 0x000D, new IntPtr(1024), s, ABORT_IF_HUNG, MS, out r);
        return s.ToString();
    }
    public static string MenuText(IntPtr m, int pos) {
        var s = new StringBuilder(256); GetMenuString(m, (uint)pos, s, 256, 0x400); return s.ToString();
    }
    // Tell a control's parent that the control changed, as a real click would.
    public static void Notify(IntPtr ctl, int code) {
        Send(GetParent(ctl), 0x0111, ((long)code << 16) | (uint)(GetDlgCtrlID(ctl) & 0xFFFF), ctl.ToInt64());
    }
}
'@
}

$WM_KILLFOCUS = 0x0008; $WM_SETTEXT = 0x000C; $WM_COMMAND = 0x0111
$EM_SETMODIFY = 0x00B9; $BM_GETCHECK = 0x00F0; $BM_CLICK = 0x00F5
$CB_GETCURSEL = 0x0147; $CB_SETCURSEL = 0x014E; $CB_FINDSTRINGEXACT = 0x0158
$CBN_SELCHANGE = 1; $IDOK = 1; $IDCANCEL = 2

# '&View Memory<tab>CTRL+M' and 'View Memory...' both compare as 'View Memory'.
function Format-MenuText([string]$Text) {
    return (($Text -split "`t")[0] -replace '&', '' -replace '\.\.\.$', '').Trim()
}

function Get-SimWindows {
    foreach ($p in Get-CiqSimProcess) { [CiqWin]::TopWindows([uint32]$p.Id) }
}

function Get-SimMainWindow {
    foreach ($h in Get-SimWindows) {
        if ([CiqWin]::GetMenu($h) -ne [IntPtr]::Zero) { return $h }
    }
    Die 'simulator main window not found'
}

function Get-MenuItems([IntPtr]$Menu) {
    for ($i = 0; $i -lt [CiqWin]::GetMenuItemCount($Menu); $i++) {
        [pscustomobject]@{
            Text = Format-MenuText ([CiqWin]::MenuText($Menu, $i))
            Id   = [CiqWin]::GetMenuItemID($Menu, $i)
            Sub  = [CiqWin]::GetSubMenu($Menu, $i)
        }
    }
}

# Choose a menu item by its path, e.g.  Invoke-SimMenu 'Settings','Display Mode','Always-On'
function Invoke-SimMenu([string[]]$Path) {
    $window = Get-SimMainWindow
    $menu = [CiqWin]::GetMenu($window)
    for ($i = 0; $i -lt $Path.Count; $i++) {
        $items = @(Get-MenuItems $menu)
        $item = $items | Where-Object { $_.Text -eq $Path[$i] } | Select-Object -First 1
        if (-not $item) { Die "menu item '$($Path[$i])' not found. Available here: $(($items.Text | Where-Object { $_ }) -join ', ')" }
        if ($i -lt $Path.Count - 1) { $menu = $item.Sub }
    }
    # Post, not Send: the item may open a modal dialog, and Send would wait for it.
    $null = [CiqWin]::PostMessage($window, $WM_COMMAND, [IntPtr][int64]$item.Id, [IntPtr]::Zero)
}

function Get-SimDialog([scriptblock]$Match) {
    foreach ($h in Get-SimWindows) { if (& $Match $h) { return $h } }
    return $null
}
function Wait-SimDialog([scriptblock]$Match, [int]$Seconds = 5) {
    for ($i = 0; $i -lt $Seconds * 10; $i++) {
        $h = Get-SimDialog $Match
        if ($h) { return $h }
        Start-Sleep -Milliseconds 100
    }
    return $null
}

function Get-DialogControls([IntPtr]$Dialog) {
    foreach ($h in [CiqWin]::Children($Dialog)) {
        [pscustomobject]@{ Handle = $h; Class = [CiqWin]::ClassOf($h); Text = [CiqWin]::TextOf($h); Id = [CiqWin]::GetDlgCtrlID($h) }
    }
}

# The system save dialog is the only one with a file-name box (control id 1001).
function Get-FileNameBox([IntPtr]$Dialog) {
    return Get-DialogControls $Dialog | Where-Object { $_.Class -eq 'Edit' -and $_.Id -eq 1001 } | Select-Object -First 1
}
$IsSaveDialog = { param($h) [CiqWin]::ClassOf($h) -eq '#32770' -and (Get-FileNameBox $h) }

# A failed capture can leave the save dialog open, which blocks every later command.
function Close-SaveDialog {
    for ($i = 0; $i -lt 3; $i++) {
        $dialog = Get-SimDialog $IsSaveDialog
        if (-not $dialog) { return }
        $null = [CiqWin]::PostMessage($dialog, $WM_COMMAND, [IntPtr]$IDCANCEL, [IntPtr]::Zero)
        Start-Sleep -Milliseconds 300
    }
}

function Save-SimScreen([string]$OutFile) {
    Close-SaveDialog
    Invoke-SimMenu 'File', 'Save Screen Capture'
    $dialog = Wait-SimDialog $IsSaveDialog
    if (-not $dialog) { return $false }
    Start-Sleep -Milliseconds 300
    $null = [CiqWin]::SendText((Get-FileNameBox $dialog).Handle, $WM_SETTEXT, 0, $OutFile)
    $null = [CiqWin]::PostMessage($dialog, $WM_COMMAND, [IntPtr]$IDOK, [IntPtr]::Zero)
    for ($i = 0; $i -lt 30; $i++) {
        if ((Test-Path -LiteralPath $OutFile) -and (Get-Item -LiteralPath $OutFile).Length -gt 0) { return $true }
        Start-Sleep -Milliseconds 100
    }
    Close-SaveDialog
    return $false
}

function Set-SimWeather([string]$Avail, [string]$Cond, [string]$Temp) {
    $isWeather = { param($h) [CiqWin]::TextOf($h) -eq 'Weather Editor' }
    if (-not (Get-SimDialog $isWeather)) { Invoke-SimMenu 'Settings', 'Set Weather' }
    $dialog = Wait-SimDialog $isWeather
    if (-not $dialog) { Die 'the Weather Editor did not open' }
    Start-Sleep -Milliseconds 300
    $problem = ''

    if ($Avail) {
        $box = Get-DialogControls $dialog | Where-Object { $_.Class -eq 'Button' -and $_.Text -eq 'Weather Data Available' } | Select-Object -First 1
        $want = if ($Avail -eq 'on') { 1 } else { 0 }
        if (-not $box) { $problem = 'availability checkbox not found' }
        elseif ([CiqWin]::Send($box.Handle, $BM_GETCHECK, 0, 0) -ne $want) { $null = [CiqWin]::Send($box.Handle, $BM_CLICK, 0, 0) }
    }
    if ($Cond -and -not $problem) {
        # The condition list is whichever drop-down contains the requested name.
        $problem = "no weather condition named '$Cond'"
        foreach ($c in Get-DialogControls $dialog | Where-Object { $_.Class -eq 'ComboBox' }) {
            $index = [CiqWin]::SendText($c.Handle, $CB_FINDSTRINGEXACT, -1, $Cond)
            if ($index -lt 0) { continue }
            $null = [CiqWin]::Send($c.Handle, $CB_SETCURSEL, $index, 0)
            [CiqWin]::Notify($c.Handle, $CBN_SELCHANGE)
            $problem = if ([CiqWin]::Send($c.Handle, $CB_GETCURSEL, 0, 0) -eq $index) { '' } else { "could not select '$Cond'" }
            break
        }
    }
    if ($Temp -and -not $problem) {
        # The box is the first Edit after its 'Temperature (C)' label; other boxes come before it.
        $edit = $null; $seenLabel = $false
        foreach ($c in Get-DialogControls $dialog) {
            if ($c.Class -eq 'Static' -and $c.Text -like 'Temperature*') { $seenLabel = $true }
            elseif ($seenLabel -and $c.Class -eq 'Edit') { $edit = $c; break }
        }
        if ($edit) {
            $null = [CiqWin]::SendText($edit.Handle, $WM_SETTEXT, 0, $Temp)
            # The number box takes over typed text when it loses focus, and only if the text
            # is flagged as modified, which WM_SETTEXT clears.
            $null = [CiqWin]::Send($edit.Handle, $EM_SETMODIFY, 1, 0)
            $null = [CiqWin]::Send($edit.Handle, $WM_KILLFOCUS, 0, 0)
        } else { $problem = 'temperature box not found' }
    }

    $label = if ($problem) { 'Cancel' } else { 'OK' }
    $button = Get-DialogControls $dialog | Where-Object { $_.Class -eq 'Button' -and (Format-MenuText $_.Text) -eq $label } | Select-Object -First 1
    if ($button) { $null = [CiqWin]::PostMessage($button.Handle, $BM_CLICK, [IntPtr]::Zero, [IntPtr]::Zero) }
    if ($problem) { Die "weather: $problem" }
    if (-not $button) { Die 'weather: OK button not found' }
    Start-Sleep -Milliseconds 500
}
