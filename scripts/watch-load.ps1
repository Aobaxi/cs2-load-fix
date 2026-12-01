param(
    [string]$LogDir,
    [int]$TimeoutHours = 10
)

$ErrorActionPreference = 'Continue'

function Show($t) { Write-Host ("{0}  {1}" -f (Get-Date -Format 'HH:mm:ss'), $t) }

# CS2 writes pwa_<steamid>_<yyyymmdd>.log into the game folder.
function Find-GameLogDir {
    foreach ($root in @(
        'C:\Program Files (x86)\Steam',
        'C:\Program Files\Steam'
    )) {
        if (-not (Test-Path -LiteralPath $root)) { continue }
        $vdf = Join-Path $root 'steamapps\libraryfolders.vdf'
        $libs = @($root)
        if (Test-Path -LiteralPath $vdf) {
            foreach ($line in Get-Content -LiteralPath $vdf) {
                if ($line -match '^\s*"path"\s+"(.+)"') { $libs += ($matches[1] -replace '\\\\', '\') }
            }
        }
        foreach ($lib in $libs) {
            $dir = Join-Path $lib 'steamapps\common\Counter-Strike Global Offensive\game\csgo'
            if (Test-Path -LiteralPath $dir) { return $dir }
        }
    }
    return $null
}

if (-not $LogDir) {
    $LogDir = Find-GameLogDir
    if (-not $LogDir) {
        Show "could not find the csgo log folder, pass -LogDir <path>"
        exit 1
    }
}
Show "log dir: $LogDir"

Show "waiting for the next cs2 launch (up to $TimeoutHours h)"
$deadline = (Get-Date).AddHours($TimeoutHours)
$seen = $false
while ((Get-Date) -lt $deadline) {
    if (Get-Process cs2 -ErrorAction SilentlyContinue) {
        if (-not $seen) { $seen = $true; Show "cs2 started" }
    } elseif ($seen) {
        break
    }
    Start-Sleep -Seconds 10
}
if (-not $seen) { Show "no launch, giving up"; exit 0 }

Show "cs2 exited, reading the newest pwa log"
Start-Sleep -Seconds 5

$file = Get-ChildItem -LiteralPath $LogDir -Filter 'pwa_*.log' |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $file) { Show "no pwa log found"; exit 1 }
Show "log: $($file.Name) ($($file.Length) bytes)"

# Load time is the gap between entering a map and the connect step succeeding.
$current = $null
foreach ($line in (Get-Content -LiteralPath $file.FullName)) {
    if ($line -notmatch '^(\d\d)/(\d\d) (\d\d):(\d\d):(\d\d)') { continue }
    $stamp = ($line -replace '^(\d\d)/(\d\d) (\d\d):(\d\d):(\d\d).*', '$1/$2 $3:$4:$5')
    try {
        $t = [datetime]::ParseExact(("{0}/{1}" -f (Get-Date).Year, $stamp), 'yyyy/MM/dd HH:mm:ss', $null)
    } catch { continue }

    if ($line -match 'Video config version number changed') {
        Show ("note: " + $line.Trim())
    }
    if ($line -match '\[Client\] Map: "(.*)"') {
        $current = @{ map = $matches[1]; start = $t; done = $false }
    }
    if ($line -match 'CGameClientConnectPrerequisite connection succeeded' -and $current -and -not $current.done) {
        $current.done = $true
        $sec = [int](($t - $current.start).TotalSeconds)
        Show ("map={0,-16} load={1,4}s  at={2}" -f $current.map, $sec, $t.ToString('HH:mm:ss'))
    }
}
Show "done"
