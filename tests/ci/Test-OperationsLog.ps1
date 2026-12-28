# Tests de operations-log.ps1, sans QlikView.
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\ci\Test-OperationsLog.ps1
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
. "$root\scripts\deployment\operations-log.ps1"
$work = Join-Path ([IO.Path]::GetTempPath()) ('journal ' + [guid]::NewGuid().ToString('N'))
$logs = "$work\logs"; $failed = 0
New-Item -ItemType Directory -Path $work | Out-Null
$names = 'RUNNER_TEMP', 'GITHUB_RUN_ID', 'GITHUB_RUN_ATTEMPT', 'GITHUB_SHA', 'GITHUB_REF_NAME', 'GITHUB_WORKFLOW', 'GITHUB_ACTOR', 'GITHUB_SERVER_URL', 'GITHUB_REPOSITORY', 'RUNNER_NAME', 'TARGET'
$saved = @{}; foreach ($name in $names) { $saved[$name] = [Environment]::GetEnvironmentVariable($name) }

function Test-Case([string]$Name, [scriptblock]$Body) {
    try { & $Body; Write-Host "[PASS] $Name" }
    catch { $script:failed++; Write-Host "::error::[FAIL] $Name : $($_.Exception.Message)" }
}
function Assert-Equal($Actual, $Expected, [string]$What) {
    if ([string]$Actual -cne [string]$Expected) { throw "$What : '$Expected' attendu, obtenu '$Actual'" }
}
# Chaque livraison simulee a son propre dossier temporaire, comme un job GitHub.
function Start-Run([int]$Id, [string]$Current = 'build-1-1') {
    $env:RUNNER_TEMP = "$work\temp$Id"; $env:GITHUB_RUN_ID = $Id
    New-Item -ItemType Directory -Path $env:RUNNER_TEMP | Out-Null
    [IO.File]::WriteAllText("$env:RUNNER_TEMP\promotion-debut.txt", (Get-Date).ToString('o'))
    [IO.File]::WriteAllText("$work\CURRENT.txt", $Current)
}
function Add-Context {
    Write-OpsEvent 'value' @{ name = 'current_file'; value = "$work\CURRENT.txt" }
    Write-OpsEvent 'value' @{ name = 'previous_build_id'; value = 'build-1-1' }
    Write-OpsEvent 'value' @{ name = 'source_hash'; value = 'ABC' }
}
function Read-Json([string]$Path) { return [IO.File]::ReadAllText($Path) | ConvertFrom-Json }

try {
    $env:GITHUB_RUN_ATTEMPT = '1'; $env:GITHUB_SHA = 'a' * 40; $env:GITHUB_REF_NAME = 'main'; $env:GITHUB_WORKFLOW = 'QlikView Promotion'
    $env:GITHUB_ACTOR = 'test'; $env:GITHUB_SERVER_URL = 'https://github.com'; $env:GITHUB_REPOSITORY = 'test/test'; $env:RUNNER_NAME = 'runner'; $env:TARGET = 'UAT'

    Test-Case 'Nomenclature : chaque code utilise est defini' {
        $code = [IO.File]::ReadAllText("$root\scripts\deployment\operations-log.ps1")
        foreach ($m in [regex]::Matches($code, "'([A-Z]{2,4}_\d{3})'")) { if (!$script:OpsErrors.Contains($m.Groups[1].Value)) { throw "code inconnu $($m.Groups[1].Value)" } }
    }
    Test-Case 'Nomenclature : classement des messages' {
        $cases = @(
            @('CFG_001', 'CONFIGURATION', 'Configuration incorrecte pour UAT'), @('SEC_001', 'CHECK_ACCESS', 'Habilitations : Tout le monde peut modifier X'),
            @('SRC_001', 'SOURCE_HASH', 'Vide app\x.qvw'), @('SRC_002', 'SOURCE_COPY', 'Sources differentes du job precedent'),
            @('QV_001', 'RELOAD_ETL', "01 bloque (aucun log apres 120 s, PID 1)`nPhase   : OUVERTURE du document"), @('QV_002', 'RELOAD_REPORTING', '02 : script interrompu avant la fin.'),
            @('QV_003', 'RELOAD_REPORTING', "02 bloque (delai total de 300 s depasse, PID 1)`nPhase   : ENREGISTREMENT ou FERMETURE"),
            @('QV_004', 'RELOAD_REPORTING', "02 bloque (delai total de 300 s depasse, PID 1)`nPhase   : SCRIPT"), @('QV_005', 'RELOAD_ETL', '01 : QlikView a rendu le code 3'),
            @('DQ_001', 'QUALITY_GATE_ETL', 'Controle DQ03 : FAIL'), @('ETL_001', 'QUALITY_GATE_ETL', 'ETL incomplet'),
            @('QVD_001', 'QVD_CHECK', "2 fichier(s)`nClients.qvd : 4 lignes, 5 attendues`nQVD absent : Primes.qvd"), @('QVD_004', 'QVD_CHECK', 'QVD vide : Primes.qvd, 0 ligne'),
            @('QVD_002', 'QVD_CHECK', 'QVD illisible : Primes.qvd'), @('QVD_003', 'QVD_CHECK', 'Primes.qvd : champs manquants PENA'), @('QVD_005', 'QVD_CHECK', 'Clients.qvd : 4 lignes, 5 attendues'),
            @('RPT_002', 'QUALITY_GATE_REPORTING', 'Reporting : Primes 7 lignes, 8 attendues'), @('KPI_001', 'QUALITY_GATE_REPORTING', "1 ecart(s)`nKPI PENA : 1 centimes, 2 attendus"),
            @('PERF_001', 'PERFORMANCE_CHECK', 'Performances : ETL en 75 s, limite 60 s'), @('DEP_003', 'BACKUP_CHECK', 'Sauvegarde inutilisable'),
            @('DEP_001', 'ACTIVATION', 'acces refuse'), @('DEP_002', 'POST_CHECK', 'fichier modifie'), @('RBK_001', 'ROLLBACK', 'version inutilisable')
        )
        foreach ($c in $cases) { Assert-Equal (Get-OpsErrorCode $c[2] $c[1]) $c[0] $c[2] }
    }
    Test-Case 'Succes : tracabilite, etapes, controles et CSV' {
        Start-Run 10 'build-10-1'
        Enter-OpsStage CONFIGURATION 'Configuration'; Add-Context
        Enter-OpsStage RELOAD_ETL 'Reload ETL' '01_Assurance_ETL.qvw'; Start-Sleep -Milliseconds 120
        Write-OpsEvent 'control' ([ordered]@{ control_id = 'DQ01'; control_name = 'a;b "c"'; expected_value = 8; actual_value = 8; delta = 0; status = 'PASS'; blocking = $true })
        Write-OpsEvent 'qvd' ([ordered]@{ file_name = 'Clients.qvd'; status = 'PASS'; record_count = 5; field_count = 4; size_bytes = 9; generation_ms = 1; problems = '' })
        Write-OpsEvent 'value' @{ name = 'deployment_activated'; value = $true }
        Complete-OpsStage
        $files = Write-OpsJournal -Root $logs -JobResult 'success' -Destination "$work\copie"
        $json = Read-Json $files[0]
        foreach ($pair in @{ environment = 'UAT'; build_id = 'build-10-1'; run_id = '10'; run_attempt = 1; branch = 'main'; workflow = 'QlikView Promotion'; actor = 'test'; runner_name = 'runner'; previous_build_id = 'build-1-1'; source_hash = 'ABC'; deployment_status = 'SUCCESS'; quality_gate = 'PASS'; rollback_status = 'NOT_NEEDED' }.GetEnumerator()) { Assert-Equal $json.($pair.Key) $pair.Value $pair.Key }
        Assert-Equal $json.commit_sha.Length 40 'commit_sha'
        Assert-Equal (@($json.stages | ForEach-Object { $_.stage }) -join ',') 'CHECKOUT,CONFIGURATION,RELOAD_ETL' 'etapes'
        if ($json.stages[2].duration_ms -lt 100 -or $json.stages[2].duration_ms -gt 5000) { throw "duree $($json.stages[2].duration_ms)" }
        if ($null -ne $json.incident -or (Test-Path "$logs\incidents\incidents.csv")) { throw 'incident inattendu' }
        Assert-Equal @(Import-Csv "$logs\quality\controles.csv" -Delimiter ';')[0].control_name 'a;b "c"' 'CSV'
        if (!(Test-Path "$work\copie\UAT_10_1.json") -or !(Test-Path "$work\copie\UAT_10_1.log")) { throw 'copie pour artefact absente' }
    }
    Test-Case 'Derive de performance signalee' {
        Start-Run 11 'build-11-1'
        $t = [datetime]::UtcNow.Ticks
        Enter-OpsStage RELOAD_ETL 'Reload ETL' '01_Assurance_ETL.qvw' $t; Write-OpsEvent 'done' @{} ($t + 90000000)
        $json = Read-Json (Write-OpsJournal -Root $logs -JobResult 'success')[0]
        $stage = $json.stages | Where-Object { $_.stage -ceq 'RELOAD_ETL' }
        Assert-Equal $stage.duration_ms 9000 'duree'; Assert-Equal $stage.drift $true 'derive'
        if (!$stage.previous_duration_ms) { throw 'duree precedente absente' }
    }
    Test-Case 'Echec avant bascule : incident complet' {
        Start-Run 12
        Add-Context; Write-OpsEvent 'plan' ([ordered]@{ control_id = 'VOL_X'; control_name = 'x'; expected_value = 1; actual_value = $null; delta = $null; status = 'NOT_EXECUTED'; blocking = $true }); Enter-OpsStage RELOAD_REPORTING 'Reload Reporting' '02_Assurance_Reporting.qvw'
        Assert-Equal (Write-OpsFailure "02_Assurance_Reporting : QlikView a rendu le code 4`nPrimes_Historique.qvd introuvable") "[QV_005] 02_Assurance_Reporting : QlikView a rendu le code 4`nPrimes_Historique.qvd introuvable" 'raison'
        Enter-OpsStage ROLLBACK 'Rollback'; Complete-OpsStage; Write-OpsEvent 'value' @{ name = 'rollback_status'; value = 'NOT_NEEDED' }
        $files = Write-OpsJournal -Root $logs -JobResult 'failure'
        $i = Read-Json $files[2]
        Assert-Equal @((Read-Json $files[0]).quality_controls)[0].status 'NOT_EXECUTED' 'controle non atteint'
        foreach ($pair in @{ status = 'FAILED'; stage = 'RELOAD_REPORTING'; application = '02_Assurance_Reporting.qvw'; error_code = 'QV_005'; exit_code = 4; source_file = 'Primes_Historique.qvd'; quality_gate = 'NOT_EXECUTED'; deployment_activated = $false; previous_version_preserved = $true; rollback_required = $false; severity = 'CRITICAL' }.GetEnumerator()) { Assert-Equal $i.($pair.Key) $pair.Value $pair.Key }
        Assert-Equal @(Import-Csv "$logs\incidents\incidents.csv" -Delimiter ';').Count 1 'incidents.csv'
    }
    Test-Case 'Echec apres bascule puis rollback en echec' {
        Start-Run 13 'build-13-1'
        Add-Context; Enter-OpsStage POST_CHECK 'Controle'; Write-OpsEvent 'value' @{ name = 'deployment_activated'; value = $true }
        $null = Write-OpsFailure 'fichier modifie'; Enter-OpsStage ROLLBACK 'Rollback'; $null = Write-OpsFailure 'version inutilisable'
        Write-OpsEvent 'value' @{ name = 'rollback_status'; value = 'FAILED' }
        $i = Read-Json (Write-OpsJournal -Root $logs -JobResult 'failure')[2]
        Assert-Equal $i.error_code 'DEP_002' 'erreur principale'; Assert-Equal $i.rollback_required $true 'rollback'; Assert-Equal $i.previous_version_preserved $false 'version'
        Assert-Equal @(Import-Csv "$logs\rollback\rollbacks.csv" -Delimiter ';')[-1].error_code 'RBK_001' 'rollbacks.csv'
    }
    Test-Case 'Annulation : etape interrompue nommee, ligne tronquee ignoree' {
        Start-Run 14
        Add-Context; Enter-OpsStage RELOAD_ETL 'Reload ETL' '01_Assurance_ETL.qvw'
        [IO.File]::AppendAllText((Get-OpsEventFile), "{`"type`":`"sta`n")
        $i = Read-Json (Write-OpsJournal -Root $logs -JobResult 'cancelled')[2]
        Assert-Equal $i.error_code 'RUN_002' 'code'; Assert-Equal $i.stage 'RELOAD_ETL' 'etape'; Assert-Equal $i.status 'CANCELLED' 'statut'
    }
    Test-Case 'Echec avant toute etape : raison reprise' {
        Start-Run 15
        [IO.File]::WriteAllText("$env:RUNNER_TEMP\promotion-raison.txt", 'Configuration incorrecte pour UAT')
        Assert-Equal (Read-Json (Write-OpsJournal -Root $logs -JobResult 'failure')[2]).error_code 'CFG_001' 'code'
    }
    Test-Case 'Colonnes modifiees : ancien CSV conserve' {
        [IO.File]::WriteAllText("$work\x.csv", "a;b`r`n1;2`r`n"); Add-OpsCsv "$work\x.csv" ([ordered]@{ a = 1; c = 3 })
        Assert-Equal (Import-Csv "$work\x.csv" -Delimiter ';').c 3 'nouveau fichier'
        if (@(Get-ChildItem "$work\x-avant-*.csv").Count -ne 1) { throw 'ancien fichier perdu' }
    }
    Test-Case 'Journal inaccessible : avertissement, pas d''erreur' {
        $env:RUNNER_TEMP = "$work\absent"
        $output = Enter-OpsStage CONFIGURATION 'x' 6>&1 | Out-String
        if ($output -notmatch '::warning::') { throw 'avertissement absent' }
        if ((Write-OpsFailure 'Configuration incorrecte' 6>$null) -cne '[CFG_001] Configuration incorrecte') { throw 'raison perdue' }
    }
} finally {
    foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name, $saved[$name]) }
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
if ($failed) { Write-Host "TESTS JOURNAL : FAIL ($failed)"; exit 1 }
Write-Host 'TESTS JOURNAL : PASS'
exit 0
