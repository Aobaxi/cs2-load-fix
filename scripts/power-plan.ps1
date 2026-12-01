param(
    [int]$MinState = 100,
    [int]$MaxState = 100,
    [switch]$Revert
)

$ErrorActionPreference = 'Continue'

function Show($t) { Write-Host $t }

$before = (powercfg /getactivescheme) -join ' '
Show "current scheme: $before"

if ($Revert) {
    # Balanced is a sane default once you stop gaming.
    powercfg /setactive SCHEME_BALANCED
    Show ("now: " + ((powercfg /getactivescheme) -join ' '))
    exit 0
}

powercfg /setactive SCHEME_MIN

# Processor floor matters more than the scheme name: Balanced with a 5% floor
# parks cores and the first map load eats the cost.
powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMIN $MinState
powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMAX $MaxState
powercfg /setactive SCHEME_CURRENT

$min = (powercfg /query SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMIN | Select-String 'Current AC Power Setting')
$max = (powercfg /query SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMAX | Select-String 'Current AC Power Setting')

Show ("min state: " + ($min -join ' '))
Show ("max state: " + ($max -join ' '))
Show ("now: " + ((powercfg /getactivescheme) -join ' '))
Show ""
Show "On a laptop this runs hot and drains the battery. Use -MinState 50 if that is too much, -Revert to go back."
