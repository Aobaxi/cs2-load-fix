param(
    [int]$Hz = 144,
    [int]$Msaa = 4,
    [int]$Vsync = 0,
    [int]$IdleSeconds = 15,
    [string]$Config
)

$ErrorActionPreference = 'Stop'

function Show($t) { Write-Host ("{0}  {1}" -f (Get-Date -Format 'HH:mm:ss'), $t) }

# CS2 keeps its video settings under <steam userdata>\<account id>\730\local\cfg\.
function Find-Cs2VideoConfig {
    $candidates = @()
    foreach ($root in @(
        'C:\Program Files (x86)\Steam',
        'C:\Program Files\Steam',
        (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent)
    )) {
        if (-not (Test-Path -LiteralPath $root)) { continue }
        $userdata = Join-Path $root 'userdata'
        if (-not (Test-Path -LiteralPath $userdata)) { continue }
        $candidates += Get-ChildItem -LiteralPath $userdata -Directory -ErrorAction SilentlyContinue |
            ForEach-Object { Join-Path $_.FullName '730\local\cfg\cs2_video.txt' }
    }
    $hit = $candidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    return $hit
}

if (-not $Config) {
    $Config = Find-Cs2VideoConfig
    if (-not $Config) {
        Show "could not find cs2_video.txt, pass -Config <path>"
        exit 1
    }
}
Show "target config: $Config"

# The game rewrites this file on exit, so we wait until cs2 is really gone.
Show "waiting for cs2 to exit (need $IdleSeconds quiet seconds)"
$absent = 0
while ($true) {
    if (Get-Process cs2 -ErrorAction SilentlyContinue) {
        $absent = 0
    } else {
        $absent += 5
        if ($absent -ge $IdleSeconds) { break }
    }
    Start-Sleep -Seconds 5
}

Start-Sleep -Seconds 3
$bak = "$Config.whale-bak"
Copy-Item -LiteralPath $Config -Destination $bak -Force
Show "backup written: $bak"

$text = [System.IO.File]::ReadAllText($Config)
$changed = @()

$next = [regex]::Replace($text, '("setting\.refreshrate_numerator"\s+)"\d+"', ('$1"' + ($Hz * 1000) + '"'))
if ($next -ne $text) { $changed += "refreshrate -> $Hz"; $text = $next }

$next = [regex]::Replace($text, '("setting\.mat_vsync"\s+)"\d+"', ('$1"' + $Vsync + '"'))
if ($next -ne $text) { $changed += "mat_vsync -> $Vsync"; $text = $next }

$next = [regex]::Replace($text, '("setting\.msaa_samples"\s+)"\d+"', ('$1"' + $Msaa + '"'))
if ($next -ne $text) { $changed += "msaa -> $Msaa"; $text = $next }

$enc = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($Config, $text, $enc)

$now = [System.IO.File]::ReadAllText($Config)
Show ("changed: " + ($changed -join '; '))
Show ("verify: hz=$($now -match ('"setting\.refreshrate_numerator"\s+"' + ($Hz * 1000) + '"')) " +
      "vsync=$($now -match ('"setting\.mat_vsync"\s+"' + $Vsync + '"')) " +
      "msaa=$($now -match ('"setting\.msaa_samples"\s+"' + $Msaa + '"')) " +
      "size=$((Get-Item -LiteralPath $Config).Length)")
Show "done"
