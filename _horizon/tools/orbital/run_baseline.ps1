# Build a separate BYOND world. Never start the normal server or reuse its data.
[CmdletBinding()]
param(
    [string]$ByondBin
)

$ErrorActionPreference = 'Stop'
if (-not $ByondBin) {
    $ByondBin = Split-Path -Parent (Get-Command dm.exe -CommandType Application).Source
}
$compiler = (Resolve-Path -LiteralPath (Join-Path $ByondBin 'dm.exe')).Path
$daemon = (Resolve-Path -LiteralPath (Join-Path $ByondBin 'dd.exe')).Path
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..\..')).Path
$name = 'orbital-' + [guid]::NewGuid().ToString('N') + '.test'
$run = Join-Path $root "tmp\$name"
$report = Join-Path $run 'data\flight.json'

Push-Location -LiteralPath $root
try {
    New-Item -ItemType Directory -Path "$run\data", "$run\_horizon" | Out-Null
    Copy-Item -LiteralPath 'rust_g.dll', 'rust_utils.dll', 'navmap_pathfinder.dll', 'dreamluau.dll' -Destination $run
    Copy-Item -LiteralPath 'strings' -Destination $run -Recurse
    Copy-Item -LiteralPath '_horizon\strings' -Destination "$run\_horizon" -Recurse
    # The entry point lives only in this wrapper. Do not call the round initializer.
    @'
#define CBT
#define ORBITAL_FLIGHT_BASELINE
#include "tgstation.dme"
#include "_maps/shuttles/mining/mining_box.dmm"
#include "_maps/shuttles/mining/mining_common_meta.dmm"
#include "_maps/shuttles/mining/mining_common_northstar.dmm"
#include "_maps/shuttles/mining/mining_delta.dmm"
#include "_maps/shuttles/mining/mining_freight.dmm"
#include "_maps/shuttles/mining/mining_kilo.dmm"
#include "_maps/shuttles/mining/mining_large.dmm"
#include "_maps/shuttles/mining/mining_nebula.dmm"
#include "_maps/shuttles/mining/mining_northstar.dmm"
#include "_maps/_horizon/shuttle/ship_delta.dmm"
/world/New()
    spawn(1200)
        shutdown()
    // qdel records world.time. At time zero QDELETED would miss a destroyed target.
    sleep(1)
    var/datum/orbital_flight_baseline/suite = new
    try
        rustg_file_write(json_encode(suite.measure_flight(), JSON_PRETTY_PRINT), "data/flight.json")
    catch(var/exception/error)
        log_world("Flight baseline failed: [error]\n[error.desc]")
    shutdown()
'@ | Set-Content -LiteralPath "$name.dme" -Encoding ASCII
    try {
        & $compiler "$name.dme"
        if ($LASTEXITCODE -ne 0) {
            throw "Flight baseline compilation failed ($LASTEXITCODE)."
        }
    } finally {
        foreach ($extension in 'dme', 'dmb', 'rsc') {
            $file = Join-Path $root "$name.$extension"
            if (Test-Path -LiteralPath $file) {
                Move-Item -LiteralPath $file -Destination $run
            }
        }
    }
    Set-Location -LiteralPath $run
    & $daemon "$name.dmb" -invisible -close -trusted -verbose
    if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $report)) {
        throw "Flight baseline produced no valid report ($LASTEXITCODE). See $run"
    }
    $result = Get-Content -LiteralPath $report -Raw -Encoding UTF8 | ConvertFrom-Json
    Write-Host "Report: $report"
    if (!$result.checks.Count -or $result.routes.Count -ne 4 -or $result.loads.Count -ne 4) {
        throw 'Incomplete flight baseline report.'
    }
    if ($result.failures.Count) {
        throw "Flight checks failed: $($result.failures -join ', ')"
    }
    Remove-Item -LiteralPath "$run\$name.dmb", "$run\$name.rsc"
    Write-Host "$($result.checks.Count) checks passed."
    $result.routes | Format-Table name, distance_ou, hold_s, hold_speed_ou_s, settled_s, peak_speed_ou_s
    $result.loads | Format-Table
} finally {
    Pop-Location
}
