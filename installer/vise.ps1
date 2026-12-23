# Optional: installs VISE 0.7.1 beside vodka.exe, so Sunset Holdings gets its own icon on the phone.
# VISE is a separate mod by letilav0 (github.com/letilav0/VISE). This downloads its official 0.7.1 release,
# checks it is exactly the file that was published, and runs VISE's own installer. Dirty Money works without it.
param([string]$Folder, [switch]$Yes)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$src = Join-Path $here 'files'
$url = 'https://github.com/letilav0/VISE/releases/download/v0.7.1/VISE-Runner-Bundle-0.7.1-windows-x64.zip'
$size = 6509257
$sha = 'fe435141e72282498aea1e2e82fd5a4058b3642964179a5935f323ef9100d2ad'
function Say([string]$t, [string]$c = 'Gray') { Write-Host $t -ForegroundColor $c }
function Stop-Here([string]$t) { Say ''; Say $t 'Red'; exit 1 }
function Hash([string]$f) {
    $s = [Security.Cryptography.SHA256]::Create()
    $r = [IO.File]::OpenRead($f)
    try { return ([BitConverter]::ToString($s.ComputeHash($r)) -replace '-', '').ToLower() } finally { $r.Dispose(); $s.Dispose() }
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

function Put-Phone {
    # The same two files Install.cmd puts in place when VISE is there. A different copy already there is kept first in
    # "Dirty Money backup", like Install.cmd does.
    $backup = Join-Path $Folder ("Dirty Money backup\" + (Get-Date -Format "yyyyMMdd-HHmmss") + "\scripts")
    foreach ($f in 'hardmode_phone.luau', 'sunset-holdings.png') {
        $from = Join-Path $src "vise\$f"
        $to = Join-Path $Folder "scripts\$f"
        if ((Test-Path -LiteralPath $to) -and (Hash $from) -eq (Hash $to)) { continue }
        if (Test-Path -LiteralPath $to) {
            New-Item -ItemType Directory -Force $backup | Out-Null
            $old = Join-Path $backup $f
            Copy-Item -LiteralPath $to -Destination $old -Force
            if ((Hash $to) -ne (Hash $old)) { throw "Could not back up $to" }
            Say "Your old $f is kept in $backup"
        }
        New-Item -ItemType Directory -Force (Split-Path -Parent $to) | Out-Null
        Copy-Item -LiteralPath $from -Destination $to -Force
        if ((Hash $from) -ne (Hash $to)) { throw "$to was not written properly. An antivirus may have blocked it." }
    }
}

Say ''
Say 'VISE for Dirty Money (optional)' 'Magenta'
Say 'VISE gives Sunset Holdings its own icon on the phone. Without it, take out the phone and press O.'
Say ''
if (-not $Folder) { $Folder = Find-Vodka }
$Folder = "$Folder".Trim().Trim('"')
if ($Folder -like '*.exe') { $Folder = Split-Path -Parent $Folder }
if (-not $Folder -or -not (Test-Path -LiteralPath (Join-Path $Folder 'vodka.exe'))) { Stop-Here "There is no vodka.exe in '$Folder'. Nothing was changed." }
$Folder = (Get-Item -LiteralPath $Folder).FullName
if (Get-Process vodka -ErrorAction SilentlyContinue | Where-Object { -not $_.Path -or (Split-Path -Parent $_.Path) -eq $Folder }) { Stop-Here 'The game is running. Close it and run this again. Nothing was changed.' }
Say "VODKA folder: $Folder" 'White'

if (Test-Path -LiteralPath (Join-Path $Folder 'vise_core.dll')) {
    $v = '?'
    try { $v = (Get-Content -Raw -LiteralPath (Join-Path $Folder 'vise-bundle.json') | ConvertFrom-Json).version } catch { }
    Say "VISE $v is already installed, so nothing is downloaded." 'Green'
    try { Put-Phone } catch { Stop-Here "Stopped: $($_.Exception.Message)" }
    Say 'The Sunset Holdings phone icon is in place.' 'Green'
    exit 0
}

Say ''
Say 'This will:'
Say '  1. Download VISE 0.7.1 (6.5 MB) from its official GitHub release:'
Say "     $url"
Say '  2. Check it is exactly the published file, and stop if not.'
Say "  3. Run VISE's own installer on the folder above, with the VISE Menu trainer (Insert key)."
Say '     It backs up any file it replaces and leaves the mods folder alone.'
Say '  4. Add the Sunset Holdings phone icon.'
Say 'To remove VISE later, use Install-VISE.cmd from its release with /uninstall.'
Say ''
if (-not $Yes -and (Read-Host 'Go ahead? (y/n)') -notmatch '^\s*y') { Say 'Nothing was changed.'; exit 0 }

$tmp = Join-Path ([IO.Path]::GetTempPath()) ('DirtyMoney-VISE-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force $tmp | Out-Null
try {
    $zip = Join-Path $tmp 'vise.zip'
    Say 'Downloading...'
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $ProgressPreference = 'SilentlyContinue'
    try { Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing } catch { Stop-Here "The download failed: $($_.Exception.Message) Nothing was changed." }
    if ((Get-Item -LiteralPath $zip).Length -ne $size -or (Hash $zip) -ne $sha) { Stop-Here 'The download is not the published VISE 0.7.1 file, so it was not used. Nothing was changed.' }
    Say 'Download checked.' 'Green'
    $out = Join-Path $tmp 'x'
    Expand-Archive -LiteralPath $zip -DestinationPath $out
    $inst = @(Get-ChildItem -LiteralPath $out -Filter 'Install-VISE.cmd' -Recurse | Select-Object -First 1)
    if (-not $inst) { Stop-Here 'Install-VISE.cmd was not in the download. Nothing was changed.' }
    Say "Running VISE's installer..."
    & cmd.exe /c "`"$($inst[0].FullName)`" /install `"$Folder`""
    $code = $LASTEXITCODE
    if ($code -ne 0 -or -not (Test-Path -LiteralPath (Join-Path $Folder 'vise_core.dll'))) { Stop-Here "VISE's installer did not finish (code $code). Read its messages above." }
    Put-Phone
} catch { Stop-Here "Stopped: $($_.Exception.Message)" }
finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
Say ''
Save-Place $Folder
Say 'VISE 0.7.1 is installed, and Sunset Holdings has its phone icon.' 'Green'
Say 'Start the game. Press Insert for the VISE Menu.'
