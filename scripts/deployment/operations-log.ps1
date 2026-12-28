# Journal d'exploitation CI/CD : JSON (automatisation), LOG (lecture), CSV (QlikView).
# Compatible Windows PowerShell 5.1. Garder ce fichier en ASCII (pas d'accents).
#
# Pendant le job, chaque fait est ajoute a un fichier d'evenements temporaire :
# rien n'est perdu si une etape echoue ou si le job est annule. La derniere
# etape du job assemble ces evenements dans le dossier logs.
# Une panne du journal affiche un avertissement et ne bloque jamais une livraison.

# Nomenclature des erreurs : code, categorie, signification.
$script:OpsErrors = [ordered]@{
    CFG_001 = 'CONFIGURATION_INVALID', 'Configuration incorrecte'
    SEC_001 = 'ACCESS_RIGHTS_INVALID', 'Habilitations non conformes'
    SRC_001 = 'SOURCE_NOT_FOUND', 'Fichier source absent ou vide'
    SRC_002 = 'SOURCE_HASH_MISMATCH', 'Empreinte SHA-256 differente'
    QV_001  = 'QLIKVIEW_OPEN_BLOCKED', 'Ouverture du document impossible'
    QV_002  = 'QLIKVIEW_SCRIPT_INTERRUPTED', 'Script QlikView interrompu'
    QV_003  = 'QLIKVIEW_CLOSE_BLOCKED', 'Enregistrement ou fermeture bloque'
    QV_004  = 'QLIKVIEW_TIMEOUT', 'Delai total du rechargement depasse'
    QV_005  = 'QLIKVIEW_EXIT_ERROR', 'QlikView termine en erreur ou sans log'
    ETL_001 = 'ETL_INCOMPLETE', 'Rechargement ETL incomplet'
    DQ_001  = 'DATA_QUALITY_FAILED', 'Controle qualite en echec'
    KPI_001 = 'KPI_MISMATCH', 'KPI different de la reference'
    QVD_001 = 'QVD_NOT_FOUND', 'QVD absent'
    QVD_002 = 'QVD_UNREADABLE', 'QVD illisible, ancien ou non relu'
    QVD_003 = 'QVD_SCHEMA_MISMATCH', 'Schema du QVD non conforme'
    QVD_004 = 'QVD_EMPTY', 'QVD vide'
    QVD_005 = 'QVD_VOLUME_MISMATCH', 'Volume du QVD incorrect'
    RPT_001 = 'REPORTING_INCOMPLETE', 'Rechargement Reporting incomplet'
    RPT_002 = 'REPORTING_VOLUME_MISMATCH', 'Volume charge dans le Reporting incorrect'
    PERF_001 = 'PERFORMANCE_LIMIT_EXCEEDED', 'Duree maximale depassee'
    DEP_001 = 'ACTIVATION_FAILED', 'Echec de la bascule'
    DEP_002 = 'POST_DEPLOYMENT_CHECK_FAILED', 'Echec du controle apres livraison'
    DEP_003 = 'BACKUP_UNUSABLE', 'Sauvegarde de la version en service inutilisable'
    RBK_001 = 'ROLLBACK_FAILED', 'Echec du rollback'
    RUN_001 = 'RUNNER_OR_NETWORK_FAILED', 'Panne hors QlikView (runner, reseau, telechargement)'
    RUN_002 = 'JOB_CANCELLED', 'Arret manuel ou delai maximal du job depasse'
}

# Code retenu quand le message ne permet pas d'etre plus precis.
$script:OpsStageErrors = @{
    CHECKOUT = 'RUN_001'; CONFIGURATION = 'CFG_001'; CHECK_ACCESS = 'SEC_001'; SOURCE_HASH = 'SRC_001'; SOURCE_COPY = 'SRC_002'
    RELOAD_ETL = 'QV_002'; QUALITY_GATE_ETL = 'ETL_001'; QVD_CHECK = 'QVD_002'
    RELOAD_REPORTING = 'QV_002'; QUALITY_GATE_REPORTING = 'RPT_001'; PERFORMANCE_CHECK = 'PERF_001'
    MANIFEST = 'DEP_001'; BACKUP_CHECK = 'DEP_003'; ACTIVATION = 'DEP_001'; POST_CHECK = 'DEP_002'; ROLLBACK = 'RBK_001'
}

function Get-OpsErrorCode([string]$Message, [string]$Stage) {
    if ($Stage -like 'RELOAD_*') {
        if ($Message -match 'Phase\s+: OUVERTURE') { return 'QV_001' }
        if ($Message -match 'Phase\s+: ENREGISTREMENT') { return 'QV_003' }
        if ($Message -match 'delai total de') { return 'QV_004' }
        if ($Message -match 'a rendu le code|sans creer de log') { return 'QV_005' }
        if ($Message -match 'introuvable|document vide') { return 'SRC_001' }
    }
    if ($Message -match '\AHabilitations') { return 'SEC_001' }
    if ($Message -match '\A(Sources differentes|Copie )') { return 'SRC_002' }
    if ($Stage -ceq 'QUALITY_GATE_ETL' -and $Message -match 'DQ\d+|Statut global') { return 'DQ_001' }
    if ($Stage -in 'QVD_CHECK', 'QUALITY_GATE_REPORTING') {
        if ($Message -match 'QVD absent') { return 'QVD_001' }
        if ($Message -match 'QVD vide') { return 'QVD_004' }
        if ($Message -match 'QVD illisible|QVD ancien|non relu') { return 'QVD_002' }
        if ($Message -match '\.qvd : champs') { return 'QVD_003' }
        if ($Message -match '\.qvd : \d+ lignes') { return 'QVD_005' }
        if ($Message -match 'Reporting : \S+ (\d+ lignes|non charge)') { return 'RPT_002' }
        if ($Message -match '(?m)^KPI ') { return 'KPI_001' }
    }
    if ($script:OpsStageErrors.ContainsKey($Stage)) { return $script:OpsStageErrors[$Stage] }
    return 'RUN_001'
}

function Get-OpsEventFile { return "$env:RUNNER_TEMP\exploitation-$env:GITHUB_RUN_ID-$env:GITHUB_RUN_ATTEMPT-$env:TARGET.jsonl" }

function Write-OpsEvent([string]$Type, $Data = @{}, [long]$Ticks = [datetime]::UtcNow.Ticks) {
    try {
        $line = [ordered]@{ type = $Type; ticks = $Ticks; process = $PID; data = $Data } | ConvertTo-Json -Depth 6 -Compress
        [IO.File]::AppendAllText((Get-OpsEventFile), "$line`n")
    } catch { Write-Host "::warning::Journal d'exploitation : $($_.Exception.Message)" }
}

# Ouvre une etape mesuree. L'etape ouverte juste avant est terminee avec succes.
function Enter-OpsStage([string]$Code, [string]$Label, [string]$Application = '', [long]$Ticks = [datetime]::UtcNow.Ticks) {
    Write-OpsEvent 'stage' ([ordered]@{ code = $Code; label = $Label; application = $Application }) $Ticks
}
function Complete-OpsStage { Write-OpsEvent 'done' }

# Memorise l'erreur et renvoie le message precede de son code.
function Write-OpsFailure([string]$Message) {
    $stage = 'CONFIGURATION'
    try {
        foreach ($line in [IO.File]::ReadAllLines((Get-OpsEventFile))) {
            $item = $line | ConvertFrom-Json
            if ($item.type -ceq 'stage') { $stage = $item.data.code }
        }
    } catch { Write-Host "::warning::Journal d'exploitation : $($_.Exception.Message)" }
    $code = Get-OpsErrorCode $Message $stage
    Write-OpsEvent 'error' ([ordered]@{ code = $code; stage = $stage; message = $Message })
    return "[$code] $Message"
}

# Transforme les evenements en etapes, controles, QVD, erreurs et valeurs.
function Read-OpsEvent([string]$Path, [string]$Result) {
    $state = [pscustomobject]@{ stages = @(); controls = @(); plan = @(); qvd = @(); sources = @(); errors = @(); values = @{}; firstTicks = [long]0 }
    if (!(Test-Path -LiteralPath $Path -PathType Leaf)) { return $state }
    $open = $null; $last = [long]0; $owner = 0
    $close = {
        param($status, $ticks)
        if ($open) {
            $open.status = $status
            $open.duration_ms = [long][Math]::Max(0, ($ticks - $open.start) / 10000)
            $state.stages += $open
        }
    }
    foreach ($line in [IO.File]::ReadAllLines($Path)) {
        # Une ligne tronquee par un arret brutal est ignoree.
        try { $item = $line | ConvertFrom-Json } catch { continue }
        $ticks = [long]$item.ticks
        if (!$state.firstTicks) { $state.firstTicks = $ticks }
        # Un autre processus prend la suite : l'etape ouverte a ete interrompue.
        if ($open -and $item.process -ne $owner) { . $close 'INTERRUPTED' $last; $open = $null }
        $owner = $item.process; $last = $ticks
        switch ($item.type) {
            'stage' {
                . $close 'PASS' $ticks
                $open = [pscustomobject]@{ stage = $item.data.code; label = $item.data.label; application = $item.data.application; status = ''; duration_ms = [long]0; start = $ticks }
            }
            'done' { . $close 'PASS' $ticks; $open = $null }
            'error' { . $close 'FAIL' $ticks; $open = $null; $state.errors += $item.data }
            'control' { $state.controls += $item.data }
            'plan' { $state.plan += $item.data }
            'source' { $state.sources += $item.data }
            'qvd' { $state.qvd += $item.data }
            'value' { $state.values[$item.data.name] = $item.data.value }
        }
    }
    . $close $(if ($Result -ceq 'SUCCESS') { 'PASS' } else { 'INTERRUPTED' }) $last
    # Controles prevus mais jamais atteints : a conserver comme non executes.
    $done = @($state.controls | ForEach-Object { $_.control_id })
    $state.controls += @($state.plan | Where-Object { $done -cnotcontains $_.control_id })
    return $state
}

# Ajoute des lignes a un CSV cumulatif (point-virgule, UTF-8), lisible par QlikView.
# Windows PowerShell ecrit {} pour un champ sans valeur : le journal doit contenir null.
function ConvertTo-OpsJson($Item) {
    [regex]::Replace(($Item | ConvertTo-Json -Depth 6), '(?m)^(\s*"\w+":\s+)\{\s*\}', '${1}null')
}

function Add-OpsCsv([string]$Path, $Rows) {
    $rows = @($Rows)
    if (!$rows.Count) { return }
    $format = {
        param($value)
        if ($null -eq $value) { return '' }
        if ($value -is [bool]) { return ([string]$value).ToLowerInvariant() }
        $text = [Convert]::ToString($value, [Globalization.CultureInfo]::InvariantCulture) -replace '\s*\r?\n\s*', ' / '
        if ($text -match '[;"]') { $text = '"' + $text.Replace('"', '""') + '"' }
        return $text
    }
    $header = @($rows[0].Keys) -join ';'
    $lines = @($rows | ForEach-Object { $row = $_; (@($row.Keys) | ForEach-Object { & $format $row[$_] }) -join ';' })
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        # Colonnes modifiees par une nouvelle version du journal : garder l'ancien fichier a part.
        if ((Get-Content -LiteralPath $Path -TotalCount 1 -Encoding UTF8) -cne $header) {
            [IO.File]::Move($Path, ($Path -replace '\.csv\z', "-avant-$env:GITHUB_RUN_ID-$env:GITHUB_RUN_ATTEMPT-$env:TARGET.csv"))
        }
    }
    if (!(Test-Path -LiteralPath $Path -PathType Leaf)) {
        [IO.File]::WriteAllText($Path, "$header`r`n", (New-Object Text.UTF8Encoding($true)))
    }
    [IO.File]::AppendAllText($Path, ($lines -join "`r`n") + "`r`n")
}

# Durees de la derniere livraison reussie de cet environnement, par etape.
function Get-OpsPreviousDuration([string]$Path, [string]$Environment, [string]$BuildId) {
    $durations = @{}
    if (!(Test-Path -LiteralPath $Path -PathType Leaf)) { return $durations }
    $rows = @(Import-Csv -LiteralPath $Path -Delimiter ';' -Encoding UTF8 |
        Where-Object { $_.environment -ceq $Environment -and $_.deployment_status -ceq 'SUCCESS' -and $_.build_id -cne $BuildId })
    if ($rows.Count) {
        $build = $rows[-1].build_id
        foreach ($row in $rows) { if ($row.build_id -ceq $build) { $durations[$row.stage] = [long]$row.duration_ms } }
    }
    return $durations
}

# Assemble et enregistre le journal d'exploitation. Renvoie les fichiers crees.
function Write-OpsJournal {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        # Resultat GitHub du job : success, failure ou cancelled.
        [Parameter(Mandatory = $true)][string]$JobResult,
        [string]$Destination,
        # Au-dela de ce rapport et de 2 s d'ecart, une etape est en derive.
        [double]$DriftRatio = 2
    )
    $status = switch ($JobResult) { 'success' { 'SUCCESS' } 'cancelled' { 'CANCELLED' } default { 'FAILED' } }
    $now = [datetime]::UtcNow
    $build = "build-$env:GITHUB_RUN_ID-$env:GITHUB_RUN_ATTEMPT"
    $state = Read-OpsEvent (Get-OpsEventFile) $status
    $stages = @($state.stages); $values = $state.values

    # Telechargement du code : mesure entre le debut du job et la premiere etape.
    $begin = "$env:RUNNER_TEMP\promotion-debut.txt"
    $started = $null
    if (Test-Path -LiteralPath $begin) { $started = [datetime]::Parse([IO.File]::ReadAllText($begin), $null, 'RoundtripKind').ToUniversalTime() }
    if ($started -and $state.firstTicks) {
        $stages = @([pscustomobject]@{ stage = 'CHECKOUT'; label = 'Checkout des sources'; application = ''; status = 'PASS'; duration_ms = [long][Math]::Max(0, ($state.firstTicks - $started.Ticks) / 10000) }) + $stages
    }

    # Erreur principale : la premiere, hors echec du rollback qui en decoule.
    $failure = $null
    if ($status -cne 'SUCCESS') {
        $failure = @($state.errors | Where-Object { $_.stage -cne 'ROLLBACK' }) | Select-Object -First 1
        if (!$failure) {
            $interrupted = @($stages | Where-Object { $_.status -ceq 'INTERRUPTED' -and $_.stage -cne 'ROLLBACK' }) | Select-Object -First 1
            $stage = if ($interrupted) { $interrupted.stage } elseif ($state.firstTicks) { 'UNKNOWN' } else { 'CONFIGURATION' }
            $reasonFile = "$env:RUNNER_TEMP\promotion-raison.txt"
            if ($status -ceq 'CANCELLED') { $code = 'RUN_002'; $message = $script:OpsErrors[$code][1] }
            elseif (Test-Path -LiteralPath $reasonFile) { $message = [IO.File]::ReadAllText($reasonFile).Trim(); $code = Get-OpsErrorCode $message $stage }
            else { $code = 'RUN_001'; $message = $script:OpsErrors[$code][1] }
            $failure = [pscustomobject]@{ code = $code; stage = $stage; message = $message }
        }
    }

    $previous = $values['previous_build_id']
    $activated = [bool]$values['deployment_activated']
    $inService = $null
    if ($values['current_file'] -and (Test-Path -LiteralPath $values['current_file'])) { $inService = [IO.File]::ReadAllText($values['current_file']).Trim() }
    $rollback = if ($values['rollback_status']) { $values['rollback_status'] } elseif ($status -ceq 'SUCCESS') { 'NOT_NEEDED' } else { 'NOT_EXECUTED' }
    $blocking = @($state.controls | Where-Object { $_.blocking -and $_.status -cnotin 'PASS', 'NOT_EXECUTED' })
    $gate = if (!@($state.controls | Where-Object { $_.status -cne 'NOT_EXECUTED' }).Count) { 'NOT_EXECUTED' } elseif ($blocking.Count) { 'FAIL' } else { 'PASS' }

    foreach ($folder in 'deployments', 'quality', 'performance', 'incidents', 'rollback') { [void][IO.Directory]::CreateDirectory("$Root\$folder") }
    $before = Get-OpsPreviousDuration "$Root\performance\etapes.csv" $env:TARGET $build
    $total = [long]0
    $stages = @(foreach ($item in $stages) {
        $total += $item.duration_ms
        $reference = $null; $delta = $null; $percent = $null; $drift = $false
        if ($before.ContainsKey($item.stage)) {
            $reference = $before[$item.stage]; $delta = $item.duration_ms - $reference
            if ($reference) { $percent = [Math]::Round(100 * $delta / $reference, 2) }
            $drift = $delta -gt 2000 -and $item.duration_ms -gt $reference * $DriftRatio
        }
        [ordered]@{ stage = $item.stage; label = $item.label; application = $item.application; status = $item.status
            duration_ms = $item.duration_ms; previous_duration_ms = $reference; delta_ms = $delta; variation_pct = $percent; drift = $drift }
    })

    $identity = [ordered]@{ timestamp_utc = $now.ToString('yyyy-MM-ddTHH:mm:ssZ'); environment = $env:TARGET; build_id = $build }
    $trace = [ordered]@{
        schema_version = 1
        timestamp_utc = $identity.timestamp_utc
        started_utc = $(if ($started) { $started.ToString('yyyy-MM-ddTHH:mm:ssZ') })
        finished_utc = $identity.timestamp_utc
        repository = $env:GITHUB_REPOSITORY
        environment = $env:TARGET
        build_id = $build
        run_id = $env:GITHUB_RUN_ID
        run_attempt = [int]$env:GITHUB_RUN_ATTEMPT
        commit_sha = $env:GITHUB_SHA
        branch = $env:GITHUB_REF_NAME
        workflow = $env:GITHUB_WORKFLOW
        actor = $env:GITHUB_ACTOR
        runner_name = $env:RUNNER_NAME
        server_name = $env:COMPUTERNAME
        previous_build_id = $previous
        source_hash = $values['source_hash']
        deployment_status = $status
        deployment_activated = $activated
        build_in_service = $inService
        quality_gate = $gate
        rollback_status = $rollback
        backup_status = $values['backup_status']
        sources_changed = $values['sources_changed']
        release_integrity = $(if ($values['release_integrity']) { $values['release_integrity'] } else { 'NOT_CHECKED' })
        acl_watch_count = $values['acl_watch_count']
        total_duration_ms = $total
        run_url = "$env:GITHUB_SERVER_URL/$env:GITHUB_REPOSITORY/actions/runs/$env:GITHUB_RUN_ID"
    }

    $incident = $null
    if ($failure) {
        $stage = @($stages | Where-Object { $_.stage -ceq $failure.stage }) | Select-Object -Last 1
        $file = [regex]::Match($failure.message, '[\w-]+\.(?:qvd|qvw|qvs|json)\b').Value
        $exit = [regex]::Match($failure.message, 'a rendu le code (-?\d+)')
        $incident = [ordered]@{
            incident_id = "INC-$env:GITHUB_RUN_ID-$env:GITHUB_RUN_ATTEMPT-$env:TARGET"
            timestamp_utc = $identity.timestamp_utc
            environment = $env:TARGET
            build_id = $build
            workflow = $env:GITHUB_WORKFLOW
            application = $(if ($stage) { $stage.application })
            stage = $failure.stage
            status = $status
            severity = $(if ($status -ceq 'CANCELLED') { 'WARNING' } else { 'CRITICAL' })
            duration_ms = $(if ($stage) { $stage.duration_ms })
            exit_code = $(if ($exit.Success) { [int]$exit.Groups[1].Value })
            error_code = $failure.code
            error_category = $script:OpsErrors[$failure.code][0]
            error_label = $script:OpsErrors[$failure.code][1]
            error_message = $failure.message
            source_file = $file
            quality_gate = $gate
            deployment_activated = $activated
            previous_version_preserved = $(if ($previous) { $inService -ceq $previous })
            rollback_required = $activated
            rollback_status = $rollback
            notification_required = $true
        }
    }

    # Dossier du jour, a l'heure locale comme le journal de promotion.
    $day = "$Root\deployments\$([datetime]::Now.ToString('yyyy\\MM\\dd'))"
    [void][IO.Directory]::CreateDirectory($day)
    $base = "$($env:TARGET)_$($env:GITHUB_RUN_ID)_$($env:GITHUB_RUN_ATTEMPT)"
    $record = [ordered]@{}
    foreach ($key in $trace.Keys) { $record[$key] = $trace[$key] }
    $record.stages = @($stages); $record.quality_controls = @($state.controls); $record.qvd_controls = @($state.qvd); $record.sources = @($state.sources); $record.incident = $incident
    $files = @("$day\$base.json", "$day\$base.log")
    [IO.File]::WriteAllText($files[0], (ConvertTo-OpsJson $record))

    # Version lisible par un humain.
    $text = @("DEPLOIEMENT $($env:TARGET) : $status", '')
    foreach ($key in $trace.Keys) { $text += '{0,-22}: {1}' -f $key, $trace[$key] }
    $text += '', 'ETAPES'
    foreach ($item in $stages) {
        $note = if ($null -ne $item.previous_duration_ms) { "  (precedent $([Math]::Round($item.previous_duration_ms / 1000, 2)) s)" } else { '' }
        if ($item.drift) { $note += '  DERIVE' }
        $text += '{0,-38} {1,8:N2} s  {2}{3}' -f $item.label, ($item.duration_ms / 1000), $item.status, $note
    }
    $text += '{0,-38} {1,8:N2} s  {2}' -f 'Total des etapes', ($total / 1000), $status
    if (@($state.controls).Count) {
        $text += '', 'CONTROLES QUALITE'
        foreach ($c in $state.controls) { $text += '{0,-16} {1,-8} attendu {2}, mesure {3}, ecart {4}  {5}' -f $c.control_id, $c.status, $c.expected_value, $c.actual_value, $c.delta, $c.control_name }
    }
    if (@($state.qvd).Count) {
        $text += '', 'CONTROLES QVD'
        foreach ($q in $state.qvd) { $text += '{0,-24} {1,-5} {2} lignes, {3} champs, {4} octets, {5} ms  {6}' -f $q.file_name, $q.status, $q.record_count, $q.field_count, $q.size_bytes, $q.generation_ms, $q.problems }
    }
    if ($incident) {
        $text += '', 'INCIDENT'
        foreach ($key in $incident.Keys) { $text += '{0,-26}: {1}' -f $key, ([string]$incident[$key] -replace '\r?\n', "`r`n                            ") }
        if ($values['rollback_detail']) { $text += '{0,-26}: {1}' -f 'rollback_detail', $values['rollback_detail'] }
    }
    [IO.File]::WriteAllText($files[1], ($text -join "`r`n") + "`r`n")

    # Historiques cumulatifs, une ligne par fait : a charger dans une application Qlik.
    Add-OpsCsv "$Root\deployments\deploiements.csv" $trace
    $rows = { param($items) foreach ($item in $items) {
        $row = [ordered]@{}; foreach ($key in $identity.Keys) { $row[$key] = $identity[$key] }
        if ($item -is [Collections.IDictionary]) { foreach ($key in $item.Keys) { $row[$key] = $item[$key] } }
        else { foreach ($property in $item.PSObject.Properties) { $row[$property.Name] = $property.Value } }
        , $row
    } }
    $performance = @(& $rows $stages)
    foreach ($row in $performance) { $row['deployment_status'] = $status }
    Add-OpsCsv "$Root\performance\etapes.csv" $performance
    Add-OpsCsv "$Root\quality\controles.csv" @(& $rows $state.controls)
    Add-OpsCsv "$Root\quality\qvd.csv" @(& $rows $state.qvd)
    Add-OpsCsv "$Root\deployments\sources.csv" @(& $rows $state.sources)
    if ($incident) {
        [IO.File]::WriteAllText("$Root\incidents\$base.json", (ConvertTo-OpsJson $incident))
        Add-OpsCsv "$Root\incidents\incidents.csv" $incident
        $files += "$Root\incidents\$base.json"
        $summary = [ordered]@{ from_build_id = $build; previous_build_id = $previous; build_in_service = $inService
            rollback_required = $activated; rollback_status = $rollback; rollback_detail = $values['rollback_detail']; error_code = $(if ($rollback -ceq 'FAILED') { 'RBK_001' }) }
        Add-OpsCsv "$Root\rollback\rollbacks.csv" @(& $rows $summary)
    }
    if ($Destination) {
        [void][IO.Directory]::CreateDirectory($Destination)
        foreach ($file in $files) {
            $name = if ($file -like "$Root\incidents\*") { "incident_$base.json" } else { Split-Path $file -Leaf }
            [IO.File]::Copy($file, "$Destination\$name", $true)
        }
    }
    return $files
}
