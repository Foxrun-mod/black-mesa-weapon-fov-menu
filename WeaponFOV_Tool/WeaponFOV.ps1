# =====================================================================
#  Weapon FOV Menu for Black Mesa  -  version 1.1.0
#
#  Reads each weapon's script from YOUR installed game and mods, changes
#  its "fov_viewmodel" value (and the zoom of the .357 and crossbow, if the
#  zoom fix is ticked), and packs the results into one file:
#      Black Mesa\bms\custom\000_WeaponFOV.vpk
#  Nothing else in the game folder is changed.
#  Uninstall: press "Remove mod" (or delete that file).
# =====================================================================
param([switch]$LoadOnly)   # -LoadOnly: define the functions, don't open the window

$ErrorActionPreference = 'Stop'

$Version      = '1.1.0'
$ToolDir      = $PSScriptRoot
$SettingsFile = Join-Path $ToolDir 'settings.json'
$ModName      = '000_WeaponFOV'
$VpkInnerDir  = 'scripts/gameplay/weapons'
$FovMin = 65
$FovMax = 110

# Zoom fix: the game's own numbers, and the game FOVs the fix accepts
$DefaultWeaponFov = 75     # used when a script has no "fov_viewmodel"
$DefaultGameFov   = 90
$GameFovMin = 75
$GameFovMax = 120
$ZoomWeapons = @{ 'weapon_357' = 'Sights'; 'weapon_crossbow' = 'Scope' }

# Reads/writes text byte for byte, whatever characters a mod author used
$Latin1 = [System.Text.Encoding]::GetEncoding(28591)

# Display name, script files it controls, optional note
$Weapons = @(
    @{ Name = 'Crowbar';         Files = @('weapon_crowbar') }
    @{ Name = 'Glock';           Files = @('weapon_glock', 'weapon_assassin_glock') }
    @{ Name = '.357 Magnum';     Files = @('weapon_357'); Note = 'Iron sights shrink at high FOV' }
    @{ Name = 'MP5';             Files = @('weapon_mp5') }
    @{ Name = 'Shotgun';         Files = @('weapon_shotgun') }
    @{ Name = 'Crossbow';        Files = @('weapon_crossbow'); Note = 'Scope view shrinks at high FOV' }
    @{ Name = 'Frag Grenades';   Files = @('weapon_frag') }
    @{ Name = 'Satchel Charges'; Files = @('weapon_satchel') }
    @{ Name = 'Tripmines';       Files = @('weapon_tripmine') }
    @{ Name = 'RPG';             Files = @('weapon_rpg') }
    @{ Name = 'Tau Cannon';      Files = @('weapon_tau') }
    @{ Name = 'Gluon Gun';       Files = @('weapon_gluon') }
    @{ Name = 'Hivehand';        Files = @('weapon_hivehand') }
    @{ Name = 'Snarks';          Files = @('weapon_snark') }
)
$OurFiles = @($Weapons | ForEach-Object { $_.Files })

# ---------------------------------------------------------------- VPK writer
$script:CrcTable = New-Object 'uint32[]' 256
for ($i = 0; $i -lt 256; $i++) {
    $c = [uint32]$i
    for ($k = 0; $k -lt 8; $k++) {
        if ($c -band 1) { $c = [uint32](0xEDB88320L -bxor ($c -shr 1)) } else { $c = [uint32]($c -shr 1) }
    }
    $script:CrcTable[$i] = $c
}

function Get-Crc32([byte[]]$bytes) {
    $crc = [uint32]::MaxValue
    foreach ($b in $bytes) {
        $crc = [uint32]($script:CrcTable[([int](($crc -bxor $b) -band 0xFF))] -bxor ($crc -shr 8))
    }
    return [uint32]($crc -bxor [uint32]::MaxValue)
}

# $files: ordered hashtable of  "weapon_xxx" -> byte[]  (all .dmx in one folder)
function Write-Vpk([string]$path, $files) {
    $ascii = [System.Text.Encoding]::ASCII
    $tree = New-Object System.IO.MemoryStream
    $tw = New-Object System.IO.BinaryWriter($tree)
    $data = New-Object System.IO.MemoryStream

    $tw.Write($ascii.GetBytes('dmx')); $tw.Write([byte]0)
    $tw.Write($ascii.GetBytes($VpkInnerDir)); $tw.Write([byte]0)
    foreach ($name in $files.Keys) {
        [byte[]]$bytes = $files[$name]
        $tw.Write($ascii.GetBytes($name)); $tw.Write([byte]0)
        $tw.Write([uint32](Get-Crc32 $bytes))   # CRC32
        $tw.Write([uint16]0)                    # preload bytes
        $tw.Write([uint16]0x7FFF)               # data lives in this same file
        $tw.Write([uint32]$data.Length)         # offset into data section
        $tw.Write([uint32]$bytes.Length)        # length
        $tw.Write([uint16]0xFFFF)               # terminator
        $data.Write($bytes, 0, $bytes.Length)
    }
    $tw.Write([byte]0)   # end of file names
    $tw.Write([byte]0)   # end of folders
    $tw.Write([byte]0)   # end of extensions
    $tw.Flush()

    # VPK version 2 (what Black Mesa's own tools write): header, tree, data,
    # then a 48-byte checksum section: MD5(tree), MD5(archive-MD5 section,
    # empty here), MD5(everything before this last hash).
    [byte[]]$treeBytes = $tree.ToArray()
    [byte[]]$dataBytes = $data.ToArray()
    $md5 = [System.Security.Cryptography.MD5]::Create()

    $body = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($body)
    $bw.Write([uint32]0x55AA1234)               # VPK signature
    $bw.Write([uint32]2)                        # version 2
    $bw.Write([uint32]$treeBytes.Length)        # tree size
    $bw.Write([uint32]$dataBytes.Length)        # file data section size
    $bw.Write([uint32]0)                        # archive MD5 section size
    $bw.Write([uint32]48)                       # other MD5 section size
    $bw.Write([uint32]0)                        # signature section size
    $bw.Write($treeBytes)
    $bw.Write($dataBytes)
    $bw.Write($md5.ComputeHash($treeBytes))
    $bw.Write($md5.ComputeHash((New-Object byte[] 0)))
    $bw.Flush()
    [byte[]]$soFar = $body.ToArray()
    $bw.Write($md5.ComputeHash($soFar))
    $bw.Flush()

    [System.IO.File]::WriteAllBytes($path, $body.ToArray())
}

# ---------------------------------------------------------------- VPK reader
# Returns a hashtable "weapon_xxx" -> byte[] of the weapon scripts in a .vpk
# (empty if the file has none, or isn't a readable .vpk).
function Read-VpkWeapons([string]$path) {
    $found = @{}
    $share = [System.IO.FileShare]::ReadWrite
    $fs = New-Object System.IO.FileStream($path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, $share)
    try {
        $br = New-Object System.IO.BinaryReader($fs)
        if ($fs.Length -lt 12 -or $br.ReadUInt32() -ne 0x55AA1234) { return $found }
        $ver = $br.ReadUInt32()
        $treeSize = $br.ReadUInt32()
        if ($ver -eq 2) { $headerSize = 28 } elseif ($ver -eq 1) { $headerSize = 12 } else { return $found }
        if ($headerSize + $treeSize -gt $fs.Length) { return $found }
        $fs.Position = $headerSize
        [byte[]]$tree = $br.ReadBytes([int]$treeSize)
        $text = $Latin1.GetString($tree)
        # Most mods have no weapon scripts, so skip the slow part for them
        if ($text.IndexOf($VpkInnerDir, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) { return $found }

        $nul = [char]0
        $pos = 0
        while ($true) {
            $end = $text.IndexOf($nul, $pos); $ext = $text.Substring($pos, $end - $pos); $pos = $end + 1
            if ($ext -eq '') { break }
            while ($true) {
                $end = $text.IndexOf($nul, $pos); $dir = $text.Substring($pos, $end - $pos); $pos = $end + 1
                if ($dir -eq '') { break }
                $wanted = ($ext -eq 'dmx' -and $dir -eq $VpkInnerDir)
                while ($true) {
                    $end = $text.IndexOf($nul, $pos); $name = $text.Substring($pos, $end - $pos); $pos = $end + 1
                    if ($name -eq '') { break }
                    $preload = [BitConverter]::ToUInt16($tree, $pos + 4)
                    if ($wanted) {
                        $archive = [BitConverter]::ToUInt16($tree, $pos + 6)
                        $offset  = [long][BitConverter]::ToUInt32($tree, $pos + 8)
                        $length  = [int][BitConverter]::ToUInt32($tree, $pos + 12)
                        $out = New-Object System.IO.MemoryStream
                        if ($preload) { $out.Write($tree, $pos + 18, $preload) }
                        if ($length) {
                            if ($archive -eq 0x7FFF) {
                                $fs.Position = $headerSize + $treeSize + $offset
                                [byte[]]$chunk = $br.ReadBytes($length)
                            } else {
                                # Data is in a numbered part: xxx_dir.vpk -> xxx_000.vpk
                                $part = ($path -replace '_dir\.vpk$', '') + ('_{0:d3}.vpk' -f [int]$archive)
                                $pf = New-Object System.IO.FileStream($part, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, $share)
                                try {
                                    $pf.Position = $offset
                                    [byte[]]$chunk = (New-Object System.IO.BinaryReader($pf)).ReadBytes($length)
                                } finally { $pf.Close() }
                            }
                            $out.Write($chunk, 0, $chunk.Length)
                        }
                        $found[$name.ToLowerInvariant()] = $out.ToArray()
                    }
                    $pos += 18 + $preload
                }
            }
        }
        return $found
    } finally { $fs.Close() }
}

# ---------------------------------------------------------------- finding the game
function Test-BmsDir([string]$dir) {
    if (-not $dir) { return $false }
    return ((Test-Path -LiteralPath (Join-Path $dir 'gameinfo.txt')) -and
            (Test-Path -LiteralPath (Join-Path $dir 'bms_misc_dir.vpk')))
}

# Every Steam library folder listed in Steam's libraryfolders.vdf
function Get-SteamLibraries([string[]]$steamDirs) {
    foreach ($s in $steamDirs) {
        if (-not $s) { continue }
        $s
        $vdf = Join-Path (Join-Path $s 'steamapps') 'libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf) {
            foreach ($m in [regex]::Matches([System.IO.File]::ReadAllText($vdf), '"path"\s+"([^"]+)"')) {
                $m.Groups[1].Value -replace '\\\\', '\'
            }
        }
    }
}

function Get-SteamDirs {
    $keys = @(
        @('HKCU:\Software\Valve\Steam', 'SteamPath'),
        @('HKLM:\SOFTWARE\WOW6432Node\Valve\Steam', 'InstallPath'),
        @('HKLM:\SOFTWARE\Valve\Steam', 'InstallPath')
    )
    foreach ($k in $keys) {
        $p = (Get-ItemProperty -Path $k[0] -ErrorAction SilentlyContinue).($k[1])
        if ($p) { $p -replace '/', '\' }
    }
}

# 1) the folder this tool sits in, 2) the folder picked last time, 3) Steam's libraries
function Find-BmsDir($settings) {
    $parent = Split-Path $ToolDir -Parent
    if (Test-BmsDir $parent) { return $parent }
    if ($settings -and (Test-BmsDir $settings.'_BlackMesaFolder')) { return $settings.'_BlackMesaFolder' }
    foreach ($lib in (Get-SteamLibraries @(Get-SteamDirs))) {
        $d = $lib
        foreach ($sub in 'steamapps', 'common', 'Black Mesa', 'bms') { $d = [System.IO.Path]::Combine($d, $sub) }
        if (Test-BmsDir $d) { return $d }
    }
    return $null
}

# ---------------------------------------------------------------- collecting scripts
# Works out which copy of each weapon script the game would use without this
# mod: bms\custom in alphabetical order first, then the base game.
# Returns Scripts (name -> bytes), Origin (name -> mod name), Before (mods that
# would load ahead of this one) and Unreadable (mods that couldn't be opened).
function Get-WeaponSources([string]$bmsDir) {
    $r = @{ Scripts = @{}; Origin = @{}; Before = @(); Unreadable = @() }
    $list = New-Object System.Collections.Generic.List[object]
    $custom = Join-Path $bmsDir 'custom'
    if (Test-Path -LiteralPath $custom) {
        $items = @(Get-ChildItem -LiteralPath $custom | Where-Object {
            ($_.PSIsContainer -or $_.Extension -eq '.vpk') -and
            $_.BaseName -ne $ModName
        })
        $names = [string[]]@($items | ForEach-Object { $_.Name })
        [Array]::Sort($names, [System.StringComparer]::OrdinalIgnoreCase)
        foreach ($n in $names) { $list.Add(@{ Name = $n; Path = (Join-Path $custom $n) }) }
    }
    $list.Add(@{ Name = 'Base game'; Path = (Join-Path $bmsDir 'bms_misc_dir.vpk'); Base = $true })

    foreach ($src in $list) {
        $scripts = @{}
        try {
            if (Test-Path -LiteralPath $src.Path -PathType Container) {
                $dir = $src.Path
                foreach ($sub in $VpkInnerDir -split '/') { $dir = Join-Path $dir $sub }
                if (Test-Path -LiteralPath $dir) {
                    foreach ($f in Get-ChildItem -LiteralPath $dir -Filter '*.dmx') {
                        $scripts[$f.BaseName.ToLowerInvariant()] = [System.IO.File]::ReadAllBytes($f.FullName)
                    }
                }
            } else {
                $scripts = Read-VpkWeapons $src.Path
            }
        } catch {
            if ($src.Base) { throw }
            $r.Unreadable += $src.Name
            continue
        }
        $ours = @($scripts.Keys | Where-Object { $OurFiles -contains $_ })
        if ($ours.Count -and -not $src.Base -and
            [string]::Compare($src.Name, "$ModName.vpk", [System.StringComparison]::OrdinalIgnoreCase) -lt 0) {
            $r.Before += $src.Name
        }
        foreach ($k in $ours) {
            if (-not $r.Scripts.ContainsKey($k)) { $r.Scripts[$k] = $scripts[$k]; $r.Origin[$k] = $src.Name }
        }
    }
    return $r
}

# Subscribed Workshop mods that contain weapon scripts. The game loads these
# before bms\custom, so they would override this mod.
function Get-WorkshopConflicts([string]$bmsDir) {
    $steamapps = Split-Path (Split-Path (Split-Path $bmsDir -Parent) -Parent) -Parent
    if (-not $steamapps) { return }
    $dir = $steamapps
    foreach ($sub in 'workshop', 'content', '362890') { $dir = Join-Path $dir $sub }
    if (-not (Test-Path -LiteralPath $dir)) { return }
    foreach ($item in Get-ChildItem -LiteralPath $dir | Where-Object { $_.PSIsContainer }) {
        foreach ($v in Get-ChildItem -LiteralPath $item.FullName -Filter '*.vpk' | Where-Object { $_.Extension -eq '.vpk' }) {
            try {
                $hit = @((Read-VpkWeapons $v.FullName).Keys | Where-Object { $OurFiles -contains $_ })
                if ($hit.Count) { $v.BaseName }
            } catch { }
        }
    }
}

function Get-FovFromScript($bytes) {
    if ($bytes -and $Latin1.GetString($bytes) -match '"fov_viewmodel"\s+"float"\s+"([0-9.]+)"') { return $Matches[1] }
    return $null
}

# Returns the script with only its FOV value changed (or added, if it has none)
function Set-FovInScript([byte[]]$bytes, [int]$fov) {
    $text = $Latin1.GetString($bytes)
    $rx = [regex]'("fov_viewmodel"\s+"float"\s+")[^"]*(")'
    if ($rx.IsMatch($text)) {
        $text = $rx.Replace($text, ('${1}' + $fov + '${2}'), 1)
    } else {
        $m = [regex]::Match($text, '(?m)^([ \t]*)"weight"[ \t]+"int"[ \t]+"[^"]*"[^\r\n]*(\r?\n)')
        if (-not $m.Success) { $m = [regex]::Match($text, '(?m)^([ \t]*)"id"[ \t]+"elementid"[ \t]+"[^"]*"[^\r\n]*(\r?\n)') }
        if (-not $m.Success) { return $null }
        $line = $m.Groups[1].Value + '"fov_viewmodel" "float" "' + $fov + '"' + $m.Groups[2].Value
        $text = $text.Insert($m.Index + $m.Length, $line)
    }
    return ,$Latin1.GetBytes($text)
}

# The player's own FOV setting. The game saves it in config.cfg; autoexec.cfg
# runs afterwards, so a value there wins.
function Get-GameFov([string]$bmsDir) {
    $fov = [double]$DefaultGameFov
    foreach ($name in 'config.cfg', 'autoexec.cfg') {
        $cfg = Join-Path (Join-Path $bmsDir 'cfg') $name
        if (-not (Test-Path -LiteralPath $cfg)) { continue }
        try { $text = [System.IO.File]::ReadAllText($cfg) } catch { continue }
        foreach ($m in [regex]::Matches($text, '(?im)^[ \t]*"?fov_desired"?[ \t]+"?([0-9]+(?:\.[0-9]+)?)')) {
            $fov = [double]::Parse($m.Groups[1].Value, [System.Globalization.CultureInfo]::InvariantCulture)
        }
    }
    return [int][Math]::Min($GameFovMax, [Math]::Max($GameFovMin, [Math]::Round($fov)))
}

# Zoomed-in FOV that keeps a weapon's original zoom feel at a game FOV above 90.
# The game zooms to a fixed FOV, so the wider you play, the bigger the jump.
#   Scope  (crossbow): same magnification as at the default game FOV.
#   Sights (.357):     same size of the gun on screen when aiming. The game draws it
#                      at  weapon FOV - (game FOV - zoom FOV).
# Never zooms in further than the original.
function Get-FixedZoom([string]$kind, [double]$zoom, [double]$weaponFov, [double]$gameFov) {
    if ($gameFov -le $DefaultGameFov) { return $zoom }
    if ($kind -eq 'Scope') {
        $rad = [Math]::PI / 360
        $new = [Math]::Atan([Math]::Tan($gameFov * $rad) * [Math]::Tan($zoom * $rad) / [Math]::Tan($DefaultGameFov * $rad)) / $rad
    } else {
        $new = $zoom + ($DefaultWeaponFov - $weaponFov) + ($gameFov - $DefaultGameFov)
    }
    return [Math]::Max($zoom, [Math]::Round($new))
}

# Returns the script with only its zoom changed. $null if it has no zoom value.
function Set-ZoomInScript([byte[]]$bytes, [string]$kind, [int]$gameFov) {
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    $text = $Latin1.GetString($bytes)
    $rx = [regex]'("fov_zoom_ironsight"\s+"float"\s+")([0-9]+(?:\.[0-9]+)?)(")'
    $m = $rx.Match($text)
    if (-not $m.Success) { return $null }
    $zoom = [double]::Parse($m.Groups[2].Value, $inv)
    $weaponFov = Get-FovFromScript $bytes
    $weaponFov = if ($weaponFov) { [double]::Parse($weaponFov, $inv) } else { [double]$DefaultWeaponFov }
    $new = Get-FixedZoom $kind $zoom $weaponFov $gameFov
    if ($new -eq $zoom) { return ,$bytes }
    $text = $rx.Replace($text, ('${1}' + $new.ToString($inv) + '${3}'), 1)
    return ,$Latin1.GetBytes($text)
}

function Read-Settings {
    if (Test-Path -LiteralPath $SettingsFile) {
        try { return (Get-Content -LiteralPath $SettingsFile -Raw | ConvertFrom-Json) } catch { }
    }
    return $null
}

# $choices: ordered "Weapon name" -> FOV, ticked weapons only.
# $zoomFov: the player's game FOV if the zoom fix is on, 0 if it is off.
# Returns a result with Count (scripts written), Skipped (weapons whose script
# wasn't understood) and ZoomSkipped (same, for the zoom fix).
function Save-Mod([string]$bmsDir, $choices, [int]$zoomFov = 0) {
    $custom = Join-Path $bmsDir 'custom'
    $vpk = Join-Path $custom "$ModName.vpk"
    $sources = Get-WeaponSources $bmsDir
    $files = [ordered]@{}
    $skipped = @()
    $zoomSkipped = @()
    foreach ($w in $Weapons) {
        $ticked = $choices.Contains($w.Name)
        $ok = $false
        foreach ($f in $w.Files) {
            if (-not $sources.Scripts.ContainsKey($f)) { continue }
            if ($ticked) {
                $new = Set-FovInScript $sources.Scripts[$f] $choices[$w.Name]
                if ($new) { $files[$f] = $new; $ok = $true }
            }
            # Also applies to an unticked weapon, which keeps its own FOV
            if ($zoomFov -gt $DefaultGameFov -and $ZoomWeapons.ContainsKey($f)) {
                [byte[]]$from = if ($files.Contains($f)) { $files[$f] } else { $sources.Scripts[$f] }
                $new = Set-ZoomInScript $from $ZoomWeapons[$f] $zoomFov
                if ($new) { $files[$f] = $new } else { $zoomSkipped += $w.Name }
            }
        }
        if ($ticked -and -not $ok) { $skipped += $w.Name }
    }
    if ($files.Count) {
        if (-not (Test-Path -LiteralPath $custom)) { [void](New-Item -ItemType Directory -Path $custom) }
        Write-Vpk $vpk $files
    } elseif (Test-Path -LiteralPath $vpk) {
        Remove-Item -LiteralPath $vpk -Force
    }

    $settings = [ordered]@{}
    foreach ($k in $choices.Keys) { $settings[$k] = $choices[$k] }
    $settings['_ZoomFix'] = ($zoomFov -gt 0)
    if ($bmsDir -ne (Split-Path $ToolDir -Parent)) { $settings['_BlackMesaFolder'] = $bmsDir }
    ($settings | ConvertTo-Json) | Set-Content -LiteralPath $SettingsFile -Encoding UTF8
    return [pscustomobject]@{ Count = $files.Count; Skipped = $skipped; ZoomSkipped = $zoomSkipped }
}

function Remove-Mod([string]$bmsDir) {
    $custom = Join-Path $bmsDir 'custom'
    foreach ($n in "$ModName.vpk", "$ModName.vpk.sound.cache") {
        $p = Join-Path $custom $n
        if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force }
    }
}

function Test-GameRunning { return [bool](Get-Process -Name 'bms' -ErrorAction SilentlyContinue) }

if ($LoadOnly) { return }

# ---------------------------------------------------------------- window
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$Title = "Weapon FOV Menu $Version"
$saved = Read-Settings

$BmsDir = Find-BmsDir $saved
while (-not $BmsDir) {
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = "Couldn't find Black Mesa. Pick its install folder (Steam > right-click Black Mesa > Manage > Browse local files)."
    if ($dlg.ShowDialog() -ne 'OK') { return }
    foreach ($d in $dlg.SelectedPath, (Join-Path $dlg.SelectedPath 'bms')) {
        if (Test-BmsDir $d) { $BmsDir = $d; break }
    }
    if (-not $BmsDir) {
        [void][System.Windows.Forms.MessageBox]::Show("That folder doesn't look like Black Mesa. Pick the folder that contains 'bms'.", $Title)
    }
}

try {
    $sources = Get-WeaponSources $BmsDir
} catch {
    [void][System.Windows.Forms.MessageBox]::Show("Couldn't read the game's weapon scripts:`n$($_.Exception.Message)", $Title)
    return
}
$conflicts = @(Get-WorkshopConflicts $BmsDir)

$form = New-Object System.Windows.Forms.Form
$form.Text = $Title
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9)

function New-Label([string]$text, [int]$x, [int]$y, [int]$w, [int]$h) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $text
    $l.UseMnemonic = $false
    $l.Location = New-Object System.Drawing.Point($x, $y)
    $l.Size = New-Object System.Drawing.Size($w, $h)
    $form.Controls.Add($l)
    return $l
}
function New-Button([string]$text, [int]$x, [int]$y, [int]$w, [int]$h) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text
    $b.Location = New-Object System.Drawing.Point($x, $y)
    $b.Size = New-Object System.Drawing.Size($w, $h)
    $form.Controls.Add($b)
    return $b
}

$from = @($sources.Origin.Values | Sort-Object -Unique) -join ', '
$y = 12
[void](New-Label "Pick a viewmodel FOV ($FovMin-$FovMax) for each weapon. Unticked weapons keep their own FOV.`nWeapon scripts from: $from" 12 $y 716 36)
$y += 40

# Warnings, only when something would stop the FOVs from working
$warn = @()
if ($conflicts.Count) {
    $warn += "These Workshop mods will override your FOVs: $($conflicts -join ', '). Copy the .vpk into bms\custom and unsubscribe (see README)."
}
if ($sources.Before.Count) {
    $warn += "These mods load before this one and will override it: $($sources.Before -join ', '). Rename them to start with a letter."
}
if ($sources.Unreadable.Count) { $warn += "Couldn't read: $($sources.Unreadable -join ', ')." }
foreach ($t in $warn) {
    $l = New-Label $t 12 $y 716 36
    $l.ForeColor = [System.Drawing.Color]::DarkRed
    $y += 38
}

[void](New-Label 'Set all to:' 12 ($y + 4) 130 20)
$allNum = New-Object System.Windows.Forms.NumericUpDown
$allNum.Minimum = $FovMin; $allNum.Maximum = $FovMax; $allNum.Value = 75
$allNum.Location = New-Object System.Drawing.Point(150, $y)
$allNum.Size = New-Object System.Drawing.Size(60, 24)
$form.Controls.Add($allNum)
$allBtn = New-Button 'Apply to all weapons' 220 ($y - 1) 150 26
$y += 38

$rows = @()
foreach ($w in $Weapons) {
    $def = Get-FovFromScript $sources.Scripts[$w.Files[0]]
    $defText = if ($def) { "default $def" } else { 'default (engine)' }
    if ($w.Note) { $defText += "`n" + $w.Note }

    $chk = New-Object System.Windows.Forms.CheckBox
    $chk.Text = $w.Name
    $chk.Location = New-Object System.Drawing.Point(12, ($y + 6))
    $chk.Size = New-Object System.Drawing.Size(135, 22)

    $bar = New-Object System.Windows.Forms.TrackBar
    $bar.Minimum = $FovMin; $bar.Maximum = $FovMax
    $bar.TickFrequency = 5; $bar.SmallChange = 1; $bar.LargeChange = 5
    $bar.Value = 75
    $bar.Location = New-Object System.Drawing.Point(150, $y)
    $bar.Size = New-Object System.Drawing.Size(300, 40)

    $num = New-Object System.Windows.Forms.NumericUpDown
    $num.Minimum = $FovMin; $num.Maximum = $FovMax; $num.Value = 75
    $num.Location = New-Object System.Drawing.Point(458, ($y + 4))
    $num.Size = New-Object System.Drawing.Size(60, 24)

    $info = New-Label $defText 526 ($y + 2) 202 34
    $info.ForeColor = [System.Drawing.Color]::DimGray

    # keep slider and number box in sync
    $bar.Tag = $num; $num.Tag = $bar
    $bar.Add_ValueChanged({ if ($this.Tag.Value -ne $this.Value) { $this.Tag.Value = $this.Value } })
    $num.Add_ValueChanged({ if ($this.Tag.Value -ne [int]$this.Value) { $this.Tag.Value = [int]$this.Value } })

    # greyed out while unticked
    $chk.Tag = @($bar, $num)
    $chk.Add_CheckedChanged({ foreach ($c in $this.Tag) { $c.Enabled = $this.Checked } })
    $bar.Enabled = $false; $num.Enabled = $false

    foreach ($c in $chk, $bar, $num) { $form.Controls.Add($c) }
    $rows += [pscustomobject]@{ Weapon = $w; Check = $chk; Bar = $bar }

    # restore the saved choice
    if ($saved -and $null -ne $saved.($w.Name)) {
        $v = [int]$saved.($w.Name)
        if ($v -ge $FovMin -and $v -le $FovMax) { $bar.Value = $v; $chk.Checked = $true }
    }
    $y += 39
}

# Zoom fix row
$y += 4
$zoomChk = New-Object System.Windows.Forms.CheckBox
$zoomChk.Text = 'Keep the original .357 and crossbow zoom feel. My game FOV:'
$zoomChk.Location = New-Object System.Drawing.Point(12, $y)
$zoomChk.Size = New-Object System.Drawing.Size(438, 22)
$zoomChk.Checked = -not ($saved -and $saved.'_ZoomFix' -eq $false)
$zoomNum = New-Object System.Windows.Forms.NumericUpDown
$zoomNum.Minimum = $GameFovMin; $zoomNum.Maximum = $GameFovMax; $zoomNum.Value = Get-GameFov $BmsDir
$zoomNum.Location = New-Object System.Drawing.Point(458, ($y - 1))
$zoomNum.Size = New-Object System.Drawing.Size(60, 24)
$zoomNum.Enabled = $zoomChk.Checked
$zoomChk.Add_CheckedChanged({ $zoomNum.Enabled = $zoomChk.Checked })
$form.Controls.Add($zoomChk); $form.Controls.Add($zoomNum)
$zoomInfo = New-Label "Read from your game settings`nOnly needed above 90" 526 ($y - 6) 202 34
$zoomInfo.ForeColor = [System.Drawing.Color]::DimGray
$y += 32

$y += 6
$save   = New-Button 'Save && apply' 12 $y 130 30
$reset  = New-Button 'Untick all' 150 $y 110 30
$remove = New-Button 'Remove mod' 268 $y 110 30
$status = New-Label '' 12 ($y + 36) 716 36
$form.ClientSize = New-Object System.Drawing.Size(740, ($y + 78))

function Set-Status([string]$text, [bool]$good) {
    $status.ForeColor = if ($good) { [System.Drawing.Color]::DarkGreen } else { [System.Drawing.Color]::DarkRed }
    $status.Text = $text
}
function Set-ErrorStatus($err) {
    $ex = $err.Exception
    while ($ex.InnerException) { $ex = $ex.InnerException }
    if ($ex -is [System.UnauthorizedAccessException]) {
        Set-Status "Windows blocked writing to the game folder. Close Black Mesa, then try again. ($($ex.Message))" $false
    } else {
        Set-Status "Error: $($ex.Message)" $false
    }
}

$allBtn.Add_Click({
    foreach ($r in $rows) { $r.Check.Checked = $true; $r.Bar.Value = [int]$allNum.Value }
})
$reset.Add_Click({ foreach ($r in $rows) { $r.Check.Checked = $false }; $zoomChk.Checked = $false })

$save.Add_Click({
    if (Test-GameRunning) { Set-Status 'Close Black Mesa first, then press Save again.' $false; return }
    try {
        $choices = [ordered]@{}
        foreach ($r in $rows) { if ($r.Check.Checked) { $choices[$r.Weapon.Name] = [int]$r.Bar.Value } }
        $zoomFov = if ($zoomChk.Checked) { [int]$zoomNum.Value } else { 0 }
        $res = Save-Mod $BmsDir $choices $zoomFov
        if ($res.Skipped.Count -or $res.ZoomSkipped.Count) {
            $msg = @()
            if ($res.Skipped.Count) { $msg += "couldn't set the FOV for: $($res.Skipped -join ', ')" }
            if ($res.ZoomSkipped.Count) { $msg += "couldn't change the zoom of: $($res.ZoomSkipped -join ', ')" }
            Set-Status "Saved, but $($msg -join '; ')." $false
        } elseif ($res.Count -and $zoomFov -gt $DefaultGameFov) {
            $what = if ($choices.Count) { "$($choices.Count) weapon(s) and the zoom fix" } else { 'only the zoom fix' }
            Set-Status "Saved $what for game FOV $zoomFov. If you change your game FOV later, save again here." $true
        } elseif ($res.Count) {
            Set-Status "Saved $($choices.Count) weapon(s). Start Black Mesa to see the change." $true
        } else {
            Set-Status 'No weapons ticked, so all weapons keep their own FOV.' $true
        }
    } catch { Set-ErrorStatus $_ }
})

$remove.Add_Click({
    if (Test-GameRunning) { Set-Status 'Close Black Mesa first, then press Remove again.' $false; return }
    $ans = [System.Windows.Forms.MessageBox]::Show(
        "Delete the mod file (bms\custom\$ModName.vpk)? Your slider choices are kept.",
        'Remove mod', 'YesNo', 'Question')
    if ($ans -ne 'Yes') { return }
    try {
        Remove-Mod $BmsDir
        Set-Status 'Mod removed. Weapons are back to their own FOVs next time you start the game.' $true
    } catch { Set-ErrorStatus $_ }
})

[void]$form.ShowDialog()
