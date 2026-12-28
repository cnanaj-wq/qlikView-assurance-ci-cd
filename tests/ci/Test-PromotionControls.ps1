# Tests de promotion-controls.ps1, sans QlikView.
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\ci\Test-PromotionControls.ps1
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
. "$root\scripts\deployment\promotion-controls.ps1"
$reference = [IO.File]::ReadAllText("$root\tests\reference\controles.json") | ConvertFrom-Json
$work = Join-Path ([IO.Path]::GetTempPath()) ('controles ' + [guid]::NewGuid().ToString('N'))
$failed = 0
New-Item -ItemType Directory -Path $work | Out-Null

function Test-Case([string]$Name, [scriptblock]$Body) {
    try { & $Body; Write-Host "[PASS] $Name" }
    catch { $script:failed++; Write-Host "::error::[FAIL] $Name : $($_.Exception.Message)" }
}
function Assert-Throws([scriptblock]$Body, [string[]]$Expected) {
    $message = $null
    try { $null = & $Body } catch { $message = $_.Exception.Message }
    if (!$message) { throw 'une erreur etait attendue' }
    foreach ($text in $Expected) { if (!$message.Contains($text)) { throw "texte absent : '$text' dans : $message" } }
}
function Write-Qvd([string]$Name, [int]$Rows, [string[]]$Fields, [datetime]$Created = [datetime]::UtcNow) {
    $xml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><QvdTableHeader><CreateUtcTime>' + $Created.ToString('yyyy-MM-dd HH:mm:ss') + '</CreateUtcTime><TableName>' + $Name + '</TableName><Fields>' +
        (($Fields | ForEach-Object { "<QvdFieldHeader><FieldName>$_</FieldName></QvdFieldHeader>" }) -join '') +
        "</Fields><NoOfRecords>$Rows</NoOfRecords></QvdTableHeader>`r`n`0binaire"
    [IO.File]::WriteAllText("$work\$Name.qvd", $xml)
}
function New-ValidData {
    $script:report = ''
    foreach ($t in $reference.tables.PSObject.Properties) {
        Write-Qvd $t.Name $t.Value.lignes $t.Value.champs
        $script:report += "20260101T000000.000+0100 0034 FROM [..\data\qvd\$($t.Name).qvd] (qvd)`r`n20260101T000000.000+0100      `t4 champs`r`n20260101T000000.000+0100      $($t.Value.lignes) lignes lues`r`n"
    }
    $script:report += "20260101T000000.000+0100 0066 FIN CHARGEMENT REPORTING`r`n"
    $script:etl = "20260101T000000.000+0100 0006 DEBUT CONTROLES QUALITE PRIMES`r`n20260101T000000.250+0100 0240 FIN CONTROLES QUALITE PRIMES`r`n"
    foreach ($q in $reference.qualite.PSObject.Properties) {
        $script:etl += "  20260101T000000.000+0100 0100 TRACE [PASS] $($q.Name) - ok`r`n  20260101T000000.000+0100 0100 [PASS] $($q.Name) - ok`r`n"
        foreach ($m in $q.Value.mesures) { $script:etl += "20260101T000000.000+0100 0100 $m : $($q.Value.attendu)`r`n" }
    }
    foreach ($t in $reference.tables.PSObject.Properties) {
        $script:etl += "  20260101T000001.000+0100 0019 STORE $($t.Name) INTO [..\data\qvd\$($t.Name).qvd] (qvd)`r`n  20260101T000001.012+0100 0021 LET x = 1`r`n"
        $script:etl += "    20260101T000002.000+0100 0100 QVD LU $($t.Name) : $($t.Value.lignes) : $(@($t.Value.champs).Count) : 10`r`n"
    }
    foreach ($k in $reference.kpi_centimes.PSObject.Properties) {
        $script:etl += "20260101T000000.000+0100 0100 TRACE KPI $($k.Name) : $($k.Value)`r`n20260101T000000.000+0100 0100 KPI $($k.Name) : $($k.Value)`r`n"
    }
}
$run = { Test-BusinessResult $work $script:etl $script:report $reference }
$qvd = { Get-QvdControl $work $script:etl $reference ([datetime]::UtcNow) $work }
function Assert-Qvd([string]$File, [string]$Expected) {
    $row = & $qvd | Where-Object { $_.file_name -ceq $File }
    if ($row.status -cne 'FAIL' -or !$row.problems.Contains($Expected)) { throw "'$Expected' attendu, obtenu : $($row.status) $($row.problems)" }
}

try {
    Test-Case 'Resultats conformes : renvoie les KPI' {
        New-ValidData
        $kpi = & $run
        if ($kpi['PENA'] -ne $reference.kpi_centimes.PENA -or $kpi.Count -ne 4) { throw 'KPI incorrects' }
    }
    Test-Case 'KPI modifie' {
        New-ValidData; $script:etl = $script:etl -replace 'KPI PENA : \d+', 'KPI PENA : 1'
        Assert-Throws $run 'KPI PENA : 1 centimes', '1 ecart(s)'
    }
    Test-Case 'KPI absent' {
        New-ValidData; $script:etl = ''
        Assert-Throws $run 'KPI PANE : 1 valeur attendue, trouve 0'
    }
    Test-Case 'Volume du QVD modifie' {
        New-ValidData; Write-Qvd 'Clients' 4 $reference.tables.Clients.champs
        Assert-Throws $run 'Clients.qvd : 4 lignes, 5 attendues'
    }
    Test-Case 'Champ supprime et champ ajoute' {
        New-ValidData; Write-Qvd 'Clients' 5 'ID_Client', 'Nom_Client', 'Segment', 'Pays'
        Assert-Throws $run 'champs manquants Ville', 'champs non prevus Pays'
    }
    Test-Case 'QVD absent' {
        New-ValidData; Remove-Item -LiteralPath "$work\Primes.qvd"
        Assert-Throws $run 'QVD absent : Primes.qvd'
    }
    Test-Case 'Table non chargee dans le Reporting' {
        New-ValidData; $script:report = $script:report.Replace('Sinistres.qvd', 'Autre.qvd')
        Assert-Throws $run 'Reporting : Sinistres non charge'
    }
    Test-Case 'Controles DQ : detail complet' {
        New-ValidData
        $all = @(Get-QualityControl $script:etl $reference)
        if ($all.Count -ne 10 -or @($all | Where-Object { $_.status -cne 'PASS' -or $_.delta -ne 0 }).Count) { throw ($all | Out-String) }
        if ($all[0].control_id -cne 'DQ01' -or $all[0].actual_value -ne 8 -or $all[0].duration_ms -ne 250) { throw ($all[0] | Out-String) }
    }
    Test-Case 'Controles DQ : echec, ecart et controle absent' {
        New-ValidData
        $script:etl = $script:etl.Replace('NOMBRE DE LIGNES : 8', 'NOMBRE DE LIGNES : 7').Replace('[PASS] DQ01', '[FAIL] DQ01').Replace('[PASS] DQ03', 'DQ03').Replace('KPI PENA : 54247', 'KPI PENA : 1').Replace('[PASS] DQ06', '[FAIL] DQ06')
        $all = @{}; foreach ($c in Get-QualityControl $script:etl $reference) { $all[$c.control_id] = $c }
        if ($all.DQ01.status -cne 'FAIL' -or $all.DQ01.delta -ne -1) { throw 'DQ01 incorrect' }
        if ($all.DQ03.status -cne 'MISSING' -or $all.DQ06.actual_value -ne 1 -or $all.KPI_PENA.status -cne 'FAIL') { throw 'DQ03, DQ06 ou KPI incorrect' }
    }
    Test-Case 'Volumes du Reporting et plan des controles' {
        New-ValidData; $script:report = $script:report.Replace('5 lignes lues', '4 lignes lues')
        $all = @{}; foreach ($c in Get-ReportingControl $script:report $reference) { $all[$c.control_id] = $c }
        if ($all.VOL_CLIENTS.delta -ne -1 -or $all.VOL_CLIENTS.status -cne 'FAIL' -or $all.VOL_PRIMES.status -cne 'PASS') { throw 'volumes incorrects' }
        if (@(Get-ControlPlan $reference | Where-Object { $_.status -ceq 'NOT_EXECUTED' }).Count -ne 15) { throw 'plan incorrect' }
    }
    Test-Case 'Controles DQ : log vide' {
        if (@(Get-QualityControl '' $reference | Where-Object { $_.status -cne 'MISSING' }).Count) { throw 'MISSING attendu partout' }
    }
    Test-Case 'QVD : conformes, avec duree, empreinte et ecart' {
        New-ValidData
        $all = @(& $qvd)
        if ($all.Count -ne 5 -or @($all | Where-Object { $_.status -cne 'PASS' }).Count) { throw ($all | Out-String) }
        if ($all[0].generation_ms -ne 12 -or $all[0].sha256.Length -ne 64 -or $all[0].delta_record_count -ne 0) { throw ($all[0] | Out-String) }
    }
    Test-Case 'QVD : absent, vide, illisible, ancien, volume, schema, non relu' {
        New-ValidData; Remove-Item -LiteralPath "$work\Clients.qvd"; Assert-Qvd 'Clients.qvd' 'QVD absent'
        New-ValidData; [IO.File]::WriteAllText("$work\Clients.qvd", ''); Assert-Qvd 'Clients.qvd' '0 octet'
        New-ValidData; Write-Qvd 'Clients' 0 $reference.tables.Clients.champs; Assert-Qvd 'Clients.qvd' '0 ligne'
        New-ValidData; [IO.File]::WriteAllText("$work\Clients.qvd", 'x'); Assert-Qvd 'Clients.qvd' 'QVD illisible'
        New-ValidData; Write-Qvd 'Clients' 5 $reference.tables.Clients.champs ([datetime]::UtcNow.AddHours(-1)); Assert-Qvd 'Clients.qvd' 'QVD ancien'
        New-ValidData; Write-Qvd 'Clients' 4 $reference.tables.Clients.champs; Assert-Qvd 'Clients.qvd' '4 lignes, 5 attendues'
        New-ValidData; Write-Qvd 'Clients' 5 'ID_Client', 'Nom_Client', 'Segment', 'Pays'; Assert-Qvd 'Clients.qvd' 'champs manquants Ville'
        New-ValidData; $script:etl = $script:etl.Replace('QVD LU Clients', 'QVD NON LU'); Assert-Qvd 'Clients.qvd' 'non relu par QlikView'
    }
    Test-Case 'Performances : normal, trop lent' {
        Test-ReloadPerformance @{ ETL = 6; Reporting = 6 } $reference $null
        Assert-Throws { Test-ReloadPerformance @{ ETL = 61 } $reference $null } 'ETL en 61 s, limite 60 s'
    }
    Test-Case 'Performances : ralentissement signale sans bloquer' {
        $previous = '{"durees_secondes":{"ETL":6}}' | ConvertFrom-Json
        $output = Test-ReloadPerformance @{ ETL = 20 } $reference $previous 6>&1 | Out-String
        if ($output -notmatch 'ETL ralenti') { throw 'avertissement absent' }
    }
    Test-Case 'Integrite : conforme, modifie, absent' {
        $release = "$work\build-1-1"; New-Item -ItemType Directory -Path $release | Out-Null
        if ((Get-ReleaseProblem $release) -notmatch 'absent') { throw 'manifeste absent non detecte' }
        [IO.File]::WriteAllText("$release\a.txt", 'a')
        "$((Get-FileHash -LiteralPath "$release\a.txt").Hash)  a.txt" | Set-Content -LiteralPath "$release\release.sha256" -Encoding ASCII
        if (Get-ReleaseProblem $release) { throw 'version conforme refusee' }
        [IO.File]::WriteAllText("$release\a.txt", 'b')
        if ((Get-ReleaseProblem $release) -ne 'fichier modifie : a.txt') { throw 'modification non detectee' }
        Remove-Item -LiteralPath "$release\a.txt"
        if ((Get-ReleaseProblem $release) -ne 'fichier absent : a.txt') { throw 'absence non detectee' }
    }
    $me = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    if ($me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        # Cas du runner heberge par GitHub.
        Test-Case 'Habilitations : compte administrateur refuse' { Assert-Throws { Test-DeploymentAccess $work } 'est administrateur' }
    } else {
        Test-Case 'Habilitations : dossier modifiable par tous refuse' {
            $folder = "$work\droits"; New-Item -ItemType Directory -Path $folder | Out-Null
            $null = Test-DeploymentAccess $folder
            $null = icacls.exe $folder /grant '*S-1-1-0:(OI)(CI)M'
            Assert-Throws { Test-DeploymentAccess $folder } 'peut modifier'
        }
    }
} finally { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
if ($failed) { Write-Host "TESTS CONTROLES : FAIL ($failed)"; exit 1 }
Write-Host 'TESTS CONTROLES : PASS'
exit 0
