param(
    [string]$SteamExe
)

$ErrorActionPreference = 'Continue'

function Show($t) { Write-Host ("{0}  {1}" -f (Get-Date -Format 'HH:mm:ss'), $t) }

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
Show "admin = $admin"
if (-not $admin) {
    Show "killing steam needs elevation, run this from an elevated PowerShell"
    exit 1
}

if (-not $SteamExe) {
    foreach ($key in 'HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam') {
        try {
            $p = (Get-ItemProperty -Path $key -Name SteamPath -ErrorAction Stop).SteamPath
            if ($p) { $SteamExe = Join-Path ($p -replace '/', '\') 'steam.exe'; break }
        } catch { }
    }
}
if (-not $SteamExe -or -not (Test-Path -LiteralPath $SteamExe)) {
    Show "steam.exe not found, pass -SteamExe <path>"
    exit 1
}
Show "steam: $SteamExe"

# Steam remembers an "run as administrator" compatibility flag here. While it is
# set, cs2 inherits elevation and things like overlays and IME start misbehaving.
foreach ($hive in 'HKCU:', 'HKLM:') {
    $path = "$hive\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers"
    $item = Get-Item $path -ErrorAction SilentlyContinue
    if (-not $item) { Show "no key: $path"; continue }
    foreach ($name in $item.GetValueNames()) {
        if ($name -like '*\Steam\steam.exe') {
            Show "found: $name = $($item.GetValue($name))"
            Remove-ItemProperty -Path $path -Name $name -ErrorAction SilentlyContinue
            Show "removed from $path"
        }
    }
}

Show "stopping steam"
Stop-Process -Name steam -Force -ErrorAction SilentlyContinue
Stop-Process -Name steamwebhelper -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 6
if (Get-Process steam -ErrorAction SilentlyContinue) {
    Show "steam is still alive, stop it by hand and start it again"
    exit 1
}

# Starting steam from this elevated process would give it the admin token again,
# so hand it to explorer, which runs as the logged-in user.
Start-Process explorer.exe -ArgumentList "`"$SteamExe`""
Show "asked explorer to start steam"
Start-Sleep -Seconds 20

$s = Get-Process steam -ErrorAction SilentlyContinue
if ($s) {
    Show "steam running, pid=$($s.Id)"
} else {
    Show "steam did not come back. start it yourself - the registry entry is already gone."
}
Show "done"
