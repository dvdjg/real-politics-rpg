$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$project = Join-Path $root "games\retro_rpg\godot-projects\real-politics"
$gdext = Join-Path $project "gdextension"

$python = Get-Command python -ErrorAction SilentlyContinue
if (-not $python) { throw "python no está en PATH" }

$godot = $env:GODOT_BIN
if (-not $godot) {
    $candidates = @(
        "E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe",
        "E:\Programa\bin\Godot\Godot_v4.8-stable_win64.exe"
    )
    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate) { $godot = $candidate; break }
    }
}
if (-not $godot) { throw "GODOT_BIN no está definido y no se encontró Godot 4.8" }

Push-Location $gdext
try {
    & $python.Source -m SCons tests -j8
    if ($LASTEXITCODE -ne 0) { throw "falló la compilación de tests C++" }
    $testExe = Join-Path $gdext "_build\tests\jsonl_logger_tests.exe"
    if (-not (Test-Path -LiteralPath $testExe)) { throw "no se encontró $testExe" }
    & $testExe
    if ($LASTEXITCODE -ne 0) { throw "fallaron los tests C++" }
} finally {
    Pop-Location
}

& $godot --headless --path $project --import | Out-Host
if ($LASTEXITCODE -ne 0) { throw "falló godot --import" }

$smokeOutput = & $godot --headless --path $project --script res://tests/phase0_smoke.gd 2>&1 | Out-String
Write-Output $smokeOutput
if ($LASTEXITCODE -ne 0 -or $smokeOutput -notmatch "PHASE0_SMOKE_OK") {
    throw "falló el smoke test de Godot/C++"
}

$directorOutput = & $godot --headless --path $project --script res://tests/director_agent_smoke.gd 2>&1 | Out-String
Write-Output $directorOutput
if ($LASTEXITCODE -ne 0 -or $directorOutput -notmatch "DIRECTOR_AGENT_SMOKE_OK") {
    throw "falló el smoke del Amo del Calabozo"
}

$voiceLabOutput = & $godot --headless --path $project --script res://tests/voice_lab_autotest.gd 2>&1 | Out-String
Write-Output $voiceLabOutput
if ($LASTEXITCODE -ne 0 -or $voiceLabOutput -notmatch "VOICE_LAB_AUTOTEST_OK") {
    throw "falló el smoke del laboratorio de voz"
}

$dialogueSpikeOutput = & $godot --headless --path $project --script res://tests/dialogue_spike_autotest.gd 2>&1 | Out-String
Write-Output $dialogueSpikeOutput
if ($LASTEXITCODE -ne 0 -or $dialogueSpikeOutput -notmatch "DIALOGUE_SPIKE_AUTOTEST_OK") {
    throw "falló el smoke del spike de diálogo clásico"
}

$voiceRulesOutput = & $godot --headless --path $project --script res://tests/voice_spike_autotest.gd 2>&1 | Out-String
Write-Output ($voiceRulesOutput -split "`n" | Select-String -Pattern "VOICE_SPIKE_").Line
if ($LASTEXITCODE -ne 0 -or $voiceRulesOutput -notmatch "VOICE_SPIKE_RULES_OK") {
    throw "falló la matriz de reglas del spike de voz PC"
}

$loreOutput = & $godot --headless --path $project --script res://tests/npc_lore_loader_smoke.gd 2>&1 | Out-String
Write-Output $loreOutput
if ($LASTEXITCODE -ne 0 -or $loreOutput -notmatch "NPC_LORE_LOADER_OK") {
    throw "falló el smoke del cargador de NPCs del lore"
}

$phase5ContractOutput = & $godot --headless --path $project --script res://tests/phase5_contract_smoke.gd 2>&1 | Out-String
Write-Output $phase5ContractOutput
if ($LASTEXITCODE -ne 0 -or $phase5ContractOutput -notmatch "PHASE5_CONTRACT_SMOKE_OK") {
    throw "falló el smoke del contrato JSON de Fase 5"
}

$phase1Output = & $godot --headless --path $project --scene res://scenes/scn_town_phase1_smoke.tscn -- --autotest 2>&1 | Out-String
Write-Output $phase1Output
if ($LASTEXITCODE -ne 0 -or $phase1Output -notmatch "PHASE1_SMOKE_OK") {
    throw "falló el smoke test de la Fase 1"
}

$phase2Output = & $godot --headless --path $project --scene res://scenes/scn_town_phase2_smoke.tscn -- --autotest 2>&1 | Out-String
Write-Output $phase2Output
if ($LASTEXITCODE -ne 0 -or $phase2Output -notmatch "PHASE2_SMOKE_OK") {
    throw "falló el smoke test de la Fase 2"
}

$pipeline3dOutput = & $godot --headless --path $project --scene res://scenes/scn_pipeline3d_smoke.tscn -- --autotest 2>&1 | Out-String
Write-Output $pipeline3dOutput
if ($LASTEXITCODE -ne 0 -or $pipeline3dOutput -notmatch "PIPELINE3D_SMOKE_OK") {
    throw "falló el smoke test del pipeline 3D"
}

$marcelinoOutput = & $godot --headless --path $project --scene res://scenes/scn_marcelino_showcase.tscn -- --autotest 2>&1 | Out-String
Write-Output $marcelinoOutput
if ($LASTEXITCODE -ne 0 -or $marcelinoOutput -notmatch "MARCELINO_SHOWCASE_OK") {
    throw "falló el smoke del modelo Marcelino"
}

$previousErrorAction = $ErrorActionPreference
$ErrorActionPreference = "Continue"
$pcAppOutput = & $godot --headless --path $project --scene res://scenes/scn_town_phase2_smoke.tscn -- --pc-autotest 2>&1 | Out-String
$pcExitCode = $LASTEXITCODE
$ErrorActionPreference = $previousErrorAction
Write-Output ($pcAppOutput -split "`n" | Select-String -Pattern "PC_APP_").Line
if ($pcExitCode -ne 0 -or $pcAppOutput -notmatch "PC_APP_SMOKE_OK") {
    throw "falló el smoke de la aplicación nativa PC"
}

$playerSimOutput = & $python.Source (Join-Path $root "scripts\tools\player_simulate.py") --headless --godot-bin $godot 2>&1 | Out-String
Write-Output $playerSimOutput
if ($LASTEXITCODE -ne 0 -or $playerSimOutput -notmatch "PLAYER_SIM_OK") {
    throw "falló la simulación de jugador de la Fase 2"
}

$traceOutput = & $python.Source (Join-Path $root "scripts\tools\ui_sessions.py") trace 2>&1 | Out-String
Write-Output $traceOutput
if ($LASTEXITCODE -ne 0 -or $traceOutput -notmatch "TRACE_OK") {
    throw "falló la verificación de trazas de sesiones UI"
}

Write-Output "TESTS_OK"
