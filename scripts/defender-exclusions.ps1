param(
    [switch]$Remove,
    [switch]$List,
    [string]$LogFile = "$PSScriptRoot\defender-exclusions.log"
)

$ErrorActionPreference = 'Continue'

function Write-Log($msg) {
    $line = "{0}  {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg
    Write-Host $line
    Add-Content -LiteralPath $LogFile -Value $line -Encoding UTF8
}

# Steam install root comes from the registry, so nothing is hardcoded.
function Get-SteamRoot {
    foreach ($key in 'HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam') {
        try {
            $p = (Get-ItemProperty -Path $key -Name SteamPath -ErrorAction Stop).SteamPath
            if ($p) { return ($p -replace '/', '\') }
        } catch { }
    }
    return $null
}

# Steam library folders are listed in libraryfolders.vdf; read the "path" values.
function Get-SteamLibraries($steamRoot) {
    $out = @()
    if ($steamRoot) { $out += $steamRoot }
    $vdf = Join-Path $steamRoot 'steamapps\libraryfolders.vdf'
    if ($steamRoot -and (Test-Path -LiteralPath $vdf)) {
        foreach ($line in Get-Content -LiteralPath $vdf) {
            if ($line -match '^\s*"path"\s+"(.+)"') {
                $out += ($matches[1] -replace '\\\\', '\')
            }
        }
    }
    return ($out | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -Unique)
}

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) {
    Write-Host "This needs an elevated PowerShell (Defender settings are machine wide)."
    exit 1
}

$pref = Get-MpPreference

if ($List) {
    Write-Log ("current paths: " + (($pref.ExclusionPath | Sort-Object) -join ' ; '))
    Write-Log ("current procs: " + (($pref.ExclusionProcess | Sort-Object) -join ' ; '))
    exit 0
}

$steam = Get-SteamRoot
if (-not $steam) { Write-Log "could not find steam root in registry" }

$paths = @()
$paths += Get-SteamLibraries $steam

# If cs2 is running, its folder is the surest answer.
$cs2 = Get-Process cs2 -ErrorAction SilentlyContinue
if ($cs2 -and $cs2.Path) { $paths += (Split-Path $cs2.Path -Parent) }

$paths = $paths | Where-Object { $_ } | Select-Object -Unique
$procs = @('cs2.exe', 'steam.exe', 'steamwebhelper.exe')

if ($Remove) {
    foreach ($p in $paths) {
        Write-Log "removing path: $p"
        Remove-MpPreference -ExclusionPath $p -ErrorAction SilentlyContinue
    }
    foreach ($n in $procs) {
        Write-Log "removing proc: $n"
        Remove-MpPreference -ExclusionProcess $n -ErrorAction SilentlyContinue
    }
} else {
    foreach ($p in $paths) {
        try { Add-MpPreference -ExclusionPath $p -ErrorAction Stop; Write-Log "path ok: $p" }
        catch { Write-Log "path FAIL: $p -> $($_.Exception.Message)" }
    }
    foreach ($n in $procs) {
        try { Add-MpPreference -ExclusionProcess $n -ErrorAction Stop; Write-Log "proc ok: $n" }
        catch { Write-Log "proc FAIL: $n -> $($_.Exception.Message)" }
    }
}

$now = Get-MpPreference
Write-Log ("verify paths: " + (($now.ExclusionPath | Sort-Object) -join ' ; '))
Write-Log ("verify procs: " + (($now.ExclusionProcess | Sort-Object) -join ' ; '))
Write-Log "done"
