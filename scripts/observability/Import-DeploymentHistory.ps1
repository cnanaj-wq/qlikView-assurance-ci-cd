# Reprise de l'historique : lit les versions deja presentes dans deployments et
# cree les memes CSV que le journal d'exploitation, dans logs\reprise.
# Lecture seule sur deployments. Relancable : logs\reprise est entierement recalcule.
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\observability\Import-DeploymentHistory.ps1
# Compatible Windows PowerShell 5.1. Garder ce fichier en ASCII (pas d'accents).
param(
    [string]$Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path,
    [string]$Repository = 'cnanaj-wq/qlikView-assurance-ci-cd'
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. "$Root\scripts\deployment\operations-log.ps1"
. "$Root\scripts\deployment\qlikview-reload.ps1"
. "$Root\scripts\deployment\promotion-controls.ps1"
$reference = [IO.File]::ReadAllText("$Root\tests\reference\controles.json") | ConvertFrom-Json
$logs = "$Root\logs"; $target = "$logs\reprise"
[void][IO.Directory]::CreateDirectory($target)
foreach ($name in 'deploiements', 'etapes', 'controles', 'qvd', 'sources', 'incidents', 'rollbacks') {
    if (Test-Path -LiteralPath "$target\$name.csv") { Remove-Item -LiteralPath "$target\$name.csv" -Force }
}
# Livraisons deja decrites par le journal d'exploitation : a ne pas compter deux fois.
$known = @()
if (Test-Path -LiteralPath "$logs\deployments\deploiements.csv") {
    $known = @(Import-Csv -LiteralPath "$logs\deployments\deploiements.csv" -Delimiter ';' -Encoding UTF8 | ForEach-Object { "$($_.environment)|$($_.build_id)" })
}
$utc = { param($date) $date.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ') }
$property = { param($item, $name) if ($item -and $item.PSObject.Properties[$name]) { $item.$name } }
$add = {
    param($file, $identity, $items, $extra)
    $rows = @(foreach ($item in $items) {
        $row = [ordered]@{}
        foreach ($key in $identity.Keys) { $row[$key] = $identity[$key] }
        if ($item -is [Collections.IDictionary]) { foreach ($key in $item.Keys) { $row[$key] = $item[$key] } }
        else { foreach ($p in $item.PSObject.Properties) { $row[$p.Name] = $p.Value } }
        if ($extra) { foreach ($key in $extra.Keys) { $row[$key] = $extra[$key] } }
        , $row
    })
    Add-OpsCsv "$target\$file.csv" $rows
}
$count = 0
foreach ($pair in @(@('DEV', '01_dev'), @('UAT', '02_uat'), @('PPROD', '03_pprod'), @('PROD', '04_prod'))) {
    $stage = $pair[0]; $dest = "$Root\deployments\$($pair[1])"
    if (!(Test-Path -LiteralPath $dest)) { continue }
    $current = if (Test-Path -LiteralPath "$dest\CURRENT.txt") { [IO.File]::ReadAllText("$dest\CURRENT.txt").Trim() }
    $folders = @(Get-ChildItem -LiteralPath $dest -Directory -Force | Where-Object { $_.Name -match '\A(\.pending-)?build-\d+-\d+\z' } |
        Sort-Object { (Get-Item -LiteralPath "$($_.FullName)\source.sha256" -ErrorAction SilentlyContinue).LastWriteTimeUtc })
    $previousTimes = @{}; $lastFolder = $null
    foreach ($folder in $folders) {
        $dir = $folder.FullName; $failed = $folder.Name.StartsWith('.pending-'); $build = $folder.Name -replace '\A\.pending-', ''
        if ($known -ccontains "$stage|$build" -or !(Test-Path -LiteralPath "$dir\source.sha256")) { continue }
        $parts = $build.Split('-')
        $deploy = if (Test-Path -LiteralPath "$dir\deploy.json") { [IO.File]::ReadAllText("$dir\deploy.json") | ConvertFrom-Json }
        $begin = (Get-Item -LiteralPath "$dir\source.sha256").LastWriteTimeUtc
        $etlPath = "$dir\app\01_Assurance_ETL.qvw"; $reportPath = "$dir\app\02_Assurance_Reporting.qvw"
        $etl = Read-QlikViewLog "$etlPath.log"
        # Un log modifie apres coup par un essai manuel ne prouve pas la livraison.
        $report = if ($failed) { '' } else { Read-QlikViewLog "$reportPath.log" }
        $etlEnd = (Get-Item -LiteralPath $etlPath).LastWriteTimeUtc
        $end = if ($deploy) { [datetime]::Parse($deploy.utc, [Globalization.CultureInfo]::InvariantCulture, 'RoundtripKind').ToUniversalTime() } else { $etlEnd }
        # Livraison en echec : dossier reste en attente, sans autre information que ses fichiers.
        $status = if ($failed) { 'FAILED' } else { 'SUCCESS' }
        $before = & $property $deploy 'previous'
        if (!$before) {
            $pointer = "$dest\before-$build.txt"
            if (Test-Path -LiteralPath $pointer) { $before = [IO.File]::ReadAllText($pointer).Trim() }
        }
        $identity = [ordered]@{ timestamp_utc = (& $utc $end); environment = $stage; build_id = $build }

        # Un document enregistre de nouveau apres la livraison fausse sa duree.
        $problem = if ($failed) { '' } else { Get-ReleaseProblem $dir }
        # Durees lues dans les dates des fichiers : enregistrement de chaque document.
        $times = [ordered]@{ RELOAD_ETL = [long]($etlEnd - $begin).TotalMilliseconds }
        if (!$failed -and $problem -notlike '*02_Assurance_Reporting.qvw') { $times.RELOAD_REPORTING = [long]((Get-Item -LiteralPath $reportPath).LastWriteTimeUtc - $etlEnd).TotalMilliseconds }
        $labels = @{ RELOAD_ETL = @('Reload 01_Assurance_ETL.qvw', '01_Assurance_ETL.qvw'); RELOAD_REPORTING = @('Reload 02_Assurance_Reporting.qvw', '02_Assurance_Reporting.qvw') }
        $total = [long]0
        $steps = @(foreach ($name in $times.Keys) {
            $value = $times[$name]; $old = $null; $delta = $null; $percent = $null; $drift = $false
            if ($previousTimes.ContainsKey($name)) {
                $old = $previousTimes[$name]; $delta = $value - $old
                if ($old) { $percent = [Math]::Round(100 * $delta / $old, 2) }
                $drift = $delta -gt 2000 -and $value -gt 2 * $old
            }
            $total += $value
            [ordered]@{ stage = $name; label = $labels[$name][0]; application = $labels[$name][1]; status = 'PASS'; duration_ms = $value
                previous_duration_ms = $old; delta_ms = $delta; variation_pct = $percent; drift = $drift }
        })
        if ($failed) {
            $steps += [ordered]@{ stage = 'RELOAD_REPORTING'; label = $labels.RELOAD_REPORTING[0]; application = $labels.RELOAD_REPORTING[1]; status = 'FAIL'; duration_ms = $null
                previous_duration_ms = $null; delta_ms = $null; variation_pct = $null; drift = $false }
        } else { foreach ($name in $times.Keys) { $previousTimes[$name] = $times[$name] } }

        # Les KPI ne sont pas traces par les premieres versions : non executes, pas en echec.
        $controls = @(Get-QualityControl $etl $reference) + @(Get-ReportingControl $report $reference)
        foreach ($control in $controls) { if ($control.status -ceq 'MISSING') { $control.status = 'NOT_EXECUTED' } }
        foreach ($control in $controls) { if ($control.control_id -ceq 'DQ06' -and $control.status -ceq 'PASS') { $control.actual_value = 0; $control.delta = 0 } }
        $previousQvd = if ($lastFolder) { "$lastFolder\data\qvd" }
        $qvd = @(Get-QvdControl "$dir\data\qvd" $etl $reference $begin $previousQvd)
        foreach ($item in $qvd) {
            # La relecture par QlikView n'existait pas encore dans ces versions.
            $problems = @($item.problems -split ' \| ' | Where-Object { $_ -and $_ -notmatch 'non relu par QlikView' })
            $item.problems = $problems -join ' | '; $item.status = if ($problems.Count) { 'FAIL' } else { 'PASS' }
        }
        $lines = @(Get-Content -LiteralPath "$dir\source.sha256" | ForEach-Object { [string]$_ })
        $oldLines = @(if ($lastFolder) { Get-Content -LiteralPath "$lastFolder\source.sha256" | ForEach-Object { [string]$_ } })
        $sources = @(foreach ($line in $lines) { [ordered]@{ file = $line.Substring(66); sha256 = $line.Substring(0, 64); changed = [bool]($oldLines.Count -and $oldLines -cnotcontains $line) } })
        $details = if (Test-Path -LiteralPath "$dir\controles.json") { [IO.File]::ReadAllText("$dir\controles.json") | ConvertFrom-Json }

        $trace = [ordered]@{
            schema_version = 1; timestamp_utc = $identity.timestamp_utc; started_utc = (& $utc $begin); finished_utc = $identity.timestamp_utc
            repository = $Repository; environment = $stage; build_id = $build; run_id = $parts[1]; run_attempt = [int]$parts[2]
            commit_sha = (& $property $deploy 'commit'); branch = 'main'; workflow = 'QlikView Promotion'; actor = (& $property $deploy 'actor')
            runner_name = $null; server_name = $env:COMPUTERNAME; previous_build_id = $before
            source_hash = (Get-FileHash -LiteralPath "$dir\source.sha256" -Algorithm SHA256).Hash
            deployment_status = $status; deployment_activated = !$failed; build_in_service = $current
            quality_gate = $(if (@($controls | Where-Object { $_.status -ceq 'FAIL' }).Count) { 'FAIL' } else { 'PASS' })
            rollback_status = 'NOT_NEEDED'; backup_status = $(if (!$before) { 'NONE' }); sources_changed = $(if ($oldLines.Count) { @($sources | Where-Object { $_.changed }).Count })
            release_integrity = $(if ($failed) { 'NOT_CHECKED' } elseif ($problem) { 'MODIFIED' } else { 'VERIFIED' }); acl_watch_count = $(if ($details) { @($details.ecriture_a_surveiller).Count }); total_duration_ms = $total
            run_url = "https://github.com/$Repository/actions/runs/$($parts[1])"
        }
        Add-OpsCsv "$target\deploiements.csv" $trace
        & $add 'etapes' $identity $steps ([ordered]@{ deployment_status = $status })
        & $add 'controles' $identity $controls $null
        & $add 'qvd' $identity $qvd $null
        & $add 'sources' $identity $sources $null
        if ($failed) {
            # Fait constate : l'ETL est termine, le Reporting n'a pas ete valide, rien n'a ete mis en service.
            $incident = [ordered]@{
                incident_id = "INC-$($parts[1])-$($parts[2])-$stage"; timestamp_utc = $identity.timestamp_utc; environment = $stage; build_id = $build; workflow = 'QlikView Promotion'
                application = '02_Assurance_Reporting.qvw'; stage = 'RELOAD_REPORTING'; status = 'FAILED'; severity = 'CRITICAL'; duration_ms = $null; exit_code = $null
                error_code = 'RPT_001'; error_category = $script:OpsErrors.RPT_001[0]; error_label = $script:OpsErrors.RPT_001[1]
                error_message = '02_Assurance_Reporting.qvw : aucun log produit pendant la livraison, cause exacte inconnue'; source_file = '02_Assurance_Reporting.qvw'
                quality_gate = 'PASS'; deployment_activated = $false; previous_version_preserved = $true; rollback_required = $false; rollback_status = 'NOT_NEEDED'; notification_required = $true
            }
            Add-OpsCsv "$target\incidents.csv" $incident
        } else { $lastFolder = $dir }
        if ($problem) { Write-Host "::warning::$stage $build : $problem" }
        $count++
    }
    foreach ($file in Get-ChildItem -LiteralPath $dest -Filter 'rollback-*.audit.json' -File) {
        $audit = [IO.File]::ReadAllText($file.FullName) | ConvertFrom-Json
        $id = [regex]::Match($file.Name, '\d+-\d+').Value
        Add-OpsCsv "$target\rollbacks.csv" ([ordered]@{
            timestamp_utc = (& $utc ([datetime]::Parse($audit.utc, [Globalization.CultureInfo]::InvariantCulture, 'RoundtripKind'))); environment = $stage
            build_id = "rollback-$id"; from_build_id = $audit.previous; previous_build_id = $audit.target; build_in_service = (& $property $audit 'observed_after')
            rollback_required = $true; rollback_status = $(if ($audit.status -ceq 'SUCCESS') { 'DONE' } else { ([string]$audit.status).ToUpperInvariant() })
            rollback_detail = (& $property $audit 'rollback_reason'); error_code = $null; duration_seconds = (& $property $audit 'duration_seconds'); kind = 'MANUAL'
        })
    }
}
Write-Host "REPRISE : $count livraison(s) dans $target"
