# Installs or removes Dirty Money in VODKA's mods folder. Goes online for nothing.
# Anything it replaces is copied first to "Dirty Money backup" beside vodka.exe. Game saves are never touched.
param([string]$Folder, [switch]$Uninstall, [switch]$Yes)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$src = Join-Path $here 'files'
$official = '7fa334ed8c5074491f20e02967de9ca5b97489c12d2c0473b1195c2a40698596'  # ViceHook 0.26.0 as released
$plugins = 'HardmodeBag.asi', 'HardmodeSave.asi', 'HardmodeScreen.asi', 'HardmodeWallet.asi', 'ModmeeFix.asi', 'HardmodeUpdates.asi'
$keep = 'settings.json', 'store.json'   # only put there when missing, so an update keeps the player's own
function Say([string]$t, [string]$c = 'Gray') { Write-Host $t -ForegroundColor $c }
function Stop-Here([string]$t) { Say ''; Say $t 'Red'; exit 1 }
function Hash([string]$f) {
    $s = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($s.ComputeHash([IO.File]::ReadAllBytes($f))) -replace '-', '').ToLower() } finally { $s.Dispose() }
}

# --- finding VODKA (the same in setup.ps1 and vise.ps1) ---
$noteFile = Join-Path $env:LOCALAPPDATA 'DirtyMoney\vodka-folder.txt'   # the VODKA folder used last time
function Test-Vodka([string]$d) { return [bool]($d -and (Test-Path -LiteralPath $d -PathType Container) -and (Test-Path -LiteralPath (Join-Path $d 'vodka.exe') -PathType Leaf)) }
function Save-Place([string]$d) {
    try { [void][IO.Directory]::CreateDirectory((Split-Path -Parent $noteFile)); [IO.File]::WriteAllText($noteFile, $d) } catch { }
}

function Get-Roots {
    # Desktop, Downloads and Documents first, then the fixed drives. No network or USB drives.
    $r = @([Environment]::GetFolderPath('Desktop'), (Join-Path $env:USERPROFILE 'Desktop'), (Join-Path $env:USERPROFILE 'Downloads'),
        [Environment]::GetFolderPath('MyDocuments'), $env:USERPROFILE)
    $r += @([IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady } | ForEach-Object { $_.RootDirectory.FullName })
    return $r
}

function Search-Vodka([string[]]$Roots, [int]$Depth = 6, [int]$Seconds = 20) {
    # Looks only at folder names and for vodka.exe, level by level, so the likely places come first.
    $skip = 'Windows', 'ProgramData', '$Recycle.Bin', 'System Volume Information', 'Recovery', 'WinSxS', 'node_modules', '.git', 'deps', 'Dirty Money backup'
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $seen = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    $queue = New-Object 'Collections.Generic.Queue[object]'
    $found = @()
    foreach ($r in $Roots) { if ($r -and [IO.Directory]::Exists($r) -and $seen.Add($r.TrimEnd('\'))) { $queue.Enqueue(@($r, 0)) } }
    while ($queue.Count -and $clock.Elapsed.TotalSeconds -lt $Seconds) {
        $d, $level = $queue.Dequeue()
        if ([IO.File]::Exists([IO.Path]::Combine($d, 'vodka.exe'))) { $found += $d.TrimEnd('\'); continue }
        if ($level -ge $Depth) { continue }
        try { $subs = [IO.Directory]::GetDirectories($d) } catch { continue }
        foreach ($s in $subs) {
            if ($skip -contains [IO.Path]::GetFileName($s)) { continue }
            if ($seen.Add($s)) { $queue.Enqueue(@($s, ($level + 1))) }
        }
    }
    return $found
}

function Select-Vodka([string[]]$found) {
    if ($found.Count -eq 1) { return $found[0] }
    Say 'More than one VODKA was found:'
    for ($i = 0; $i -lt $found.Count; $i++) { Say "  $($i + 1). $($found[$i])" }
    for ($try = 0; $try -lt 5; $try++) {
        $n = 0
        if ([int]::TryParse((Read-Host 'Which one do you play with? Type its number'), [ref]$n) -and $n -ge 1 -and $n -le $found.Count) { return $found[$n - 1] }
        Say "Type a number from 1 to $($found.Count)." 'Yellow'
    }
    Stop-Here 'No folder chosen. Nothing was changed.'
}

function Read-Vodka {
    Say 'VODKA was not found by itself.'
    for ($try = 0; $try -lt 5; $try++) {
        $a = "$(Read-Host 'Drag vodka.exe into this window and press Enter')".Trim().TrimStart('&').Trim().Trim('"', "'")
        if ($a -like '*.exe') { try { $a = Split-Path -Parent $a } catch { $a = '' } }
        $ok = $false
        try { $ok = Test-Vodka $a } catch { }
        if ($ok) { return $a }
        if ($a) { Say "There is no vodka.exe in '$a'. Try again." 'Yellow' }
        else { Say 'That was empty. Open the folder you start VODKA from, then drag the file vodka.exe onto this window.' 'Yellow' }
    }
    Stop-Here 'VODKA was not found. Nothing was changed.'
}

function Find-Vodka([string[]]$Roots = (Get-Roots)) {
    # 1. The game that is running now
    $run = @(Get-Process vodka -ErrorAction SilentlyContinue | Where-Object { $_.Path } | ForEach-Object { Split-Path -Parent $_.Path } | Select-Object -Unique)
    if ($run.Count -eq 1) { Save-Place $run[0]; return $run[0] }
    # 2. The folder this was extracted in, or the two above it
    $d = $here
    for ($i = 0; $i -lt 3 -and $d; $i++) { if (Test-Vodka $d) { return $d }; $d = Split-Path -Parent $d }
    # 3. The one used last time
    try { $last = [IO.File]::ReadAllText($noteFile).Trim(); if (Test-Vodka $last) { return $last } } catch { }
    # 4. Where launchers put it
    $l = $env:LOCALAPPDATA
    $found = @("$l\AmericasLauncher\sources\vodka\target\release", "$l\VODKA", "$l\VODKA\bin" | Where-Object { Test-Vodka $_ })
    if (-not $found -and (Test-Path -LiteralPath "$l\AmericasLauncher")) {
        $found = @(Get-ChildItem -LiteralPath "$l\AmericasLauncher" -Filter vodka.exe -Recurse -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -notmatch '\\deps\\' } | ForEach-Object { $_.DirectoryName } | Select-Object -Unique)
    }
    # 5. Anywhere else likely
    if (-not $found) {
        Say 'Looking for VODKA on this PC. This can take up to 20 seconds...'
        $found = @(Search-Vodka $Roots)
    }
    if ($found) { return (Select-Vodka $found) }
    return (Read-Vodka)
}
# --- end of finding VODKA ---

Say ''
Say 'Dirty Money 0.43.1' 'Magenta'
Say 'For GTA VI offline story mode on VODKA.'
Say ''
if (-not $Folder) { $Folder = Find-Vodka }
$Folder = "$Folder".Trim().Trim('"')
if ($Folder -like '*.exe') { $Folder = Split-Path -Parent $Folder }
if (-not $Folder -or -not (Test-Path -LiteralPath (Join-Path $Folder 'vodka.exe'))) { Stop-Here "There is no vodka.exe in '$Folder'. Nothing was changed." }
$Folder = (Get-Item -LiteralPath $Folder).FullName
if (Get-Process vodka -ErrorAction SilentlyContinue | Where-Object { -not $_.Path -or (Split-Path -Parent $_.Path) -eq $Folder }) { Stop-Here 'The game is running. Close it and run this again. Nothing was changed.' }
$mods = Join-Path $Folder 'mods'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backup = Join-Path $Folder "Dirty Money backup\$stamp"
$script:saved = 0
function Save-Old([string]$file) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { return }
    $to = Join-Path $backup $file.Substring($Folder.Length).TrimStart('\')
    New-Item -ItemType Directory -Force (Split-Path -Parent $to) | Out-Null
    Copy-Item -LiteralPath $file -Destination $to
    if ((Hash $file) -ne (Hash $to)) { throw "Could not back up $file" }
    $script:saved++
}
function Put([string]$from, [string]$to) {
    if (Test-Path -LiteralPath $to) { if ((Hash $from) -eq (Hash $to)) { return }; Save-Old $to }
    New-Item -ItemType Directory -Force (Split-Path -Parent $to) | Out-Null
    Copy-Item -LiteralPath $from -Destination $to -Force
    Unblock-File -LiteralPath $to
    if (-not (Test-Path -LiteralPath $to) -or (Hash $from) -ne (Hash $to)) { throw "$to was not written properly. An antivirus may have blocked it." }
}

Say "VODKA folder: $Folder" 'White'
if ($Uninstall) {
    if (-not $Yes -and (Read-Host 'Remove Dirty Money from it? (y/n)') -notmatch '^\s*y') { Say 'Nothing was changed.'; exit 0 }
    try {
        $files = @($plugins | ForEach-Object { Join-Path $mods $_ })
        foreach ($m in 'hardmode_stash', 'bag_pay', 'heist_board', 'car_heist') {
            $d = Join-Path $mods "scripts\$m"
            if (Test-Path -LiteralPath $d) { $files += @(Get-ChildItem -LiteralPath $d -Recurse -File | ForEach-Object { $_.FullName }) }
        }
        $files += 'scripts\hardmode_phone.luau', 'scripts\sunset-holdings.png', 'scripts\.data\hardmode_phone.json' | ForEach-Object { Join-Path $Folder $_ }
        $files = @($files | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf })
        foreach ($f in $files) { Save-Old $f }
        foreach ($f in $files) { Remove-Item -LiteralPath $f -Force }
        foreach ($m in 'hardmode_stash', 'bag_pay', 'heist_board', 'car_heist') {
            $d = Join-Path $mods "scripts\$m"
            if ((Test-Path -LiteralPath $d) -and -not (Get-ChildItem -LiteralPath $d -Recurse -File)) { Remove-Item -LiteralPath $d -Recurse -Force }
        }
    } catch { Stop-Here "Stopped: $($_.Exception.Message)" }
    if (Test-Path -LiteralPath $noteFile) { Remove-Item -LiteralPath $noteFile -Force -ErrorAction SilentlyContinue }
    Say "Removed $($files.Count) files." 'Green'
    if ($script:saved) { Say "They, and your stash, are kept in: $backup" }
    Say 'ViceHook and ViceMenu were left in place, because other mods may use them.'
    exit 0
}

# What will happen to ViceHook
$dll = Join-Path $mods 'ViceHook.dll'
$ours = Join-Path $src 'vicehook\ViceHook.dll'
$newHook = $true
if (Test-Path -LiteralPath $dll) {
    $h = Hash $dll
    $v = [version]'0.0'
    $null = [version]::TryParse("$((Get-Item -LiteralPath $dll).VersionInfo.FileVersion)".Trim(), [ref]$v)
    if ($h -eq (Hash $ours)) { $newHook = $false; Say 'ViceHook: the right one is already there.' }
    elseif ($h -eq $official) { Say 'ViceHook: 0.26.0 is there. It will be swapped for the copy with the VODKA start-up fix.' }
    elseif ($v -gt [version]'0.26.0') { $newHook = $false; Say "ViceHook: yours is newer ($v) and stays. The mod was made on 0.26.0." 'Yellow' }
    else { Say "ViceHook: yours ($v) is older and will be updated to 0.26.0." }
} else { Say 'ViceHook 0.26.0 and ViceMenu will be installed too.' }
$menu = Join-Path $mods 'ViceMenu.asi'
$newMenu = $newHook -or -not (Test-Path -LiteralPath $menu)
$vise = Test-Path -LiteralPath (Join-Path $Folder 'vise_core.dll')
if ($vise) { Say 'VISE: found, so the phone gets a Sunset Holdings icon.' }
else { Say 'VISE: not found. That is fine: take out the phone and press O to open Sunset Holdings.' }
if (-not $Yes -and (Read-Host 'Install? (y/n)') -notmatch '^\s*y') { Say 'Nothing was changed.'; exit 0 }
try {
    if ($newHook) { Put $ours $dll }
    if ($newMenu) { Put (Join-Path $src 'vicehook\ViceMenu.asi') $menu }
    foreach ($m in 'hardmode_stash', 'bag_pay', 'heist_board', 'car_heist') {
        $d = Join-Path $mods "scripts\$m"
        # An update: the player's own stash is copied first as well
        if (Test-Path -LiteralPath $d) { Get-ChildItem -LiteralPath $d -Filter *.json -File | ForEach-Object { Save-Old $_.FullName } }
        foreach ($f in Get-ChildItem -LiteralPath (Join-Path $src "scripts\$m") -File) {
            $to = Join-Path $d $f.Name
            if ($keep -contains $f.Name -and (Test-Path -LiteralPath $to)) { continue }
            Put $f.FullName $to
        }
    }
    foreach ($p in $plugins) { Put (Join-Path $src "plugins\$p") (Join-Path $mods $p) }
    if ($vise) { foreach ($f in 'hardmode_phone.luau', 'sunset-holdings.png') { Put (Join-Path $src "vise\$f") (Join-Path $Folder "scripts\$f") } }
} catch {
    Say "Stopped: $($_.Exception.Message)" 'Red'
    if ($script:saved) { Say "Files it had replaced are in: $backup" }
    exit 1
}
Say ''
Save-Place $Folder
Say 'Installed. Start the game and load your story save.' 'Green'
if ($script:saved) { Say "Files it replaced are kept in: $backup" }
Say 'Open README.txt for how to play.'
