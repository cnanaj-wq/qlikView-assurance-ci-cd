# Controles de promotion, executes dans chaque environnement avant la bascule.
# Compatible Windows PowerShell 5.1. Garder ce fichier en ASCII (pas d'accents).
# Les valeurs attendues sont dans tests\reference\controles.json.

# Ligne emise par le script QlikView (ignore l'echo des instructions TRACE).
$script:LogPrefix = '(?m)^[ \t]*\d{8}T\S+[ \t]+\d+[ \t]+'

# Integrite d'une version livree : renvoie '' si tout est conforme, sinon le probleme.
function Get-ReleaseProblem([string]$Directory) {
    $manifest = Join-Path $Directory 'release.sha256'
    if (!(Test-Path -LiteralPath $manifest -PathType Leaf)) { return 'manifeste release.sha256 absent' }
    $lines = @(Get-Content -LiteralPath $manifest)
    if (!$lines.Count) { return 'manifeste vide' }
    foreach ($line in $lines) {
        if ($line -notmatch '\A([0-9A-Fa-f]{64})  (.+)\z') { return 'manifeste illisible' }
        $hash = $Matches[1]; $rel = $Matches[2]
        $file = Join-Path $Directory $rel
        if (!(Test-Path -LiteralPath $file -PathType Leaf)) { return "fichier absent : $rel" }
        if ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ine $hash) { return "fichier modifie : $rel" }
    }
    return ''
}

# Habilitations. Bloquant : compte administrateur, dossier modifiable par tous.
# Renvoie les autres droits d'ecriture a surveiller.
function Test-DeploymentAccess([string]$Path) {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw "Habilitations : le compte $($identity.Name) est administrateur, droits excessifs pour une livraison"
    }
    # Tout le monde, Anonyme, Utilisateurs, Invites.
    $forbidden = 'S-1-1-0', 'S-1-5-7', 'S-1-5-32-545', 'S-1-5-32-546'
    # Systeme, Administrateurs, Createur proprietaire et le compte de livraison.
    $expected = 'S-1-5-18', 'S-1-5-32-544', 'S-1-3-0', $identity.User.Value
    # Ecrire, ajouter, supprimer, changer les droits, prendre possession, GENERIC_WRITE, GENERIC_ALL.
    $writeMask = 0x2 -bor 0x4 -bor 0x40 -bor 0x10000 -bor 0x40000 -bor 0x80000 -bor 0x40000000 -bor 0x10000000
    $watch = @()
    foreach ($rule in (Get-Acl -LiteralPath $Path).GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])) {
        if ($rule.AccessControlType -ne 'Allow' -or !([int]$rule.FileSystemRights -band $writeMask)) { continue }
        $sid = $rule.IdentityReference.Value
        if ($expected -contains $sid) { continue }
        $name = try { $rule.IdentityReference.Translate([Security.Principal.NTAccount]).Value } catch { $sid }
        if ($forbidden -contains $sid) { throw "Habilitations : $name peut modifier $Path" }
        if ($watch -notcontains $name) { $watch += $name }
    }
    return , $watch
}

# En-tete XML d'un QVD : lecture independante de QlikView (lignes et champs).
function Read-QvdHeader([string]$Path) {
    if (!(Test-Path -LiteralPath $Path -PathType Leaf)) { throw "QVD absent : $(Split-Path $Path -Leaf)" }
    $stream = [IO.File]::OpenRead($Path)
    try {
        $buffer = New-Object byte[] ([Math]::Min($stream.Length, 1MB))
        $count = $stream.Read($buffer, 0, $buffer.Length)
    } finally { $stream.Dispose() }
    $text = [Text.Encoding]::UTF8.GetString($buffer, 0, $count)
    $end = $text.IndexOf('</QvdTableHeader>')
    if ($end -lt 0) { throw "QVD illisible : $(Split-Path $Path -Leaf)" }
    $xml = [xml]$text.Substring(0, $end + 17).TrimStart([char]0xFEFF)
    $node = $xml.SelectSingleNode('/QvdTableHeader/CreateUtcTime')
    $created = $null
    if ($node -and $node.InnerText) {
        $created = [datetime]::ParseExact($node.InnerText, 'yyyy-MM-dd HH:mm:ss', [Globalization.CultureInfo]::InvariantCulture, 'AssumeUniversal,AdjustToUniversal')
    }
    return [pscustomobject]@{
        CreatedUtc = $created
        Rows   = [int]$xml.QvdTableHeader.NoOfRecords
        Fields = @($xml.QvdTableHeader.Fields.QvdFieldHeader | ForEach-Object { $_.FieldName })
    }
}

# Test fonctionnel et non-regression : QVD, Reporting et KPI compares a la reference.
# Liste tous les ecarts en une fois. Renvoie les KPI mesures.
function Test-BusinessResult([string]$QvdPath, [string]$EtlLog, [string]$ReportLog, $Reference) {
    $gaps = @()
    foreach ($table in $Reference.tables.PSObject.Properties) {
        $name = $table.Name; $expected = $table.Value
        try {
            $header = Read-QvdHeader (Join-Path $QvdPath "$name.qvd")
            if ($header.Rows -ne $expected.lignes) { $gaps += "$name.qvd : $($header.Rows) lignes, $($expected.lignes) attendues" }
            $missing = @($expected.champs | Where-Object { $header.Fields -cnotcontains $_ })
            $added = @($header.Fields | Where-Object { $expected.champs -cnotcontains $_ })
            if ($missing.Count) { $gaps += "$name.qvd : champs manquants $($missing -join ', ')" }
            if ($added.Count) { $gaps += "$name.qvd : champs non prevus $($added -join ', ')" }
        } catch { $gaps += $_.Exception.Message }
        $pattern = '(?i)\\' + [regex]::Escape($name) + '\.qvd\][^\r\n]*\r?\n[^\r\n]*\r?\n[ \t]*\S+[ \t]+(\d+)[ \t]+(?:lignes|lines)'
        $match = [regex]::Match($ReportLog, $pattern)
        if (!$match.Success) { $gaps += "Reporting : $name non charge" }
        elseif ([int]$match.Groups[1].Value -ne $expected.lignes) { $gaps += "Reporting : $name $($match.Groups[1].Value) lignes, $($expected.lignes) attendues" }
    }
    if ($ReportLog -notmatch ($script:LogPrefix + 'FIN CHARGEMENT REPORTING')) { $gaps += 'Reporting : fin de chargement absente' }
    $kpi = [ordered]@{}
    foreach ($item in $Reference.kpi_centimes.PSObject.Properties) {
        $found = [regex]::Matches($EtlLog, $script:LogPrefix + 'KPI[ \t]+' + [regex]::Escape($item.Name) + '[ \t]*:[ \t]*(-?\d+)[ \t]*\r?$')
        if ($found.Count -ne 1) { $gaps += "KPI $($item.Name) : 1 valeur attendue, trouve $($found.Count)"; continue }
        $value = [long]$found[0].Groups[1].Value
        $kpi[$item.Name] = $value
        if ($value -ne $item.Value) { $gaps += "KPI $($item.Name) : $value centimes, $($item.Value) attendus" }
    }
    if ($gaps.Count) { throw "Test fonctionnel et non-regression : $($gaps.Count) ecart(s)`n$($gaps -join "`n")" }
    return $kpi
}

# Performances : limite absolue bloquante, ralentissement signale sans bloquer.
function Test-ReloadPerformance($Durations, $Reference, $Previous) {
    foreach ($name in $Durations.Keys) {
        $seconds = $Durations[$name]
        $limit = $Reference.performances.secondes_max.$name
        if (!$limit) { throw "Performances : limite absente pour $name" }
        if ($seconds -gt $limit) { throw "Performances : $name en $seconds s, limite $limit s" }
        $before = if ($Previous -and $Previous.PSObject.Properties['durees_secondes']) { $Previous.durees_secondes.$name }
        if ($before -and $seconds -gt 10 -and $seconds -gt $before * $Reference.performances.alerte_ralentissement) {
            Write-Host "::warning::$name ralenti : $seconds s contre $before s pour la version en service"
        }
    }
}

# Heure d'une ligne du log QlikView, par exemple 20261227T154737.398+0100.
function ConvertFrom-QlikViewTime([string]$Text) {
    return [datetime]::ParseExact($Text.Substring(0, 19), 'yyyyMMdd\THHmmss.fff', [Globalization.CultureInfo]::InvariantCulture)
}

# Detail des controles DQ et des KPI, lu dans le log ETL. Ne leve pas d'erreur
# pour un controle en echec : l'appelant enregistre tout, puis decide.
function Get-QualityControl([string]$EtlLog, $Reference) {
    $measure = {
        param($label)
        $found = [regex]::Matches($EtlLog, $script:LogPrefix + [regex]::Escape($label) + '[ \t]*:[ \t]*(-?\d+)[ \t]*\r?$')
        if ($found.Count -eq 1) { [long]$found[0].Groups[1].Value }
    }
    # Les controles sont calcules ensemble : la duree mesuree est celle du bloc.
    $duration = $null
    $first = [regex]::Match($EtlLog, '(?m)^[ \t]*(\d{8}T\S+)[ \t]+\d+[ \t]+DEBUT CONTROLES QUALITE PRIMES')
    $last = [regex]::Match($EtlLog, '(?m)^[ \t]*(\d{8}T\S+)[ \t]+\d+[ \t]+FIN CONTROLES QUALITE PRIMES')
    if ($first.Success -and $last.Success) {
        $duration = [long]((ConvertFrom-QlikViewTime $last.Groups[1].Value) - (ConvertFrom-QlikViewTime $first.Groups[1].Value)).TotalMilliseconds
    }
    $new = {
        param($id, $name, $table, $expected, $actual, $severity, $status)
        [pscustomobject][ordered]@{
            control_id = $id; control_name = $name; application = '01_Assurance_ETL.qvw'; table_name = $table
            expected_value = $expected; actual_value = $actual; delta = $(if ($null -ne $actual) { $actual - $expected })
            severity = $severity; status = $status; blocking = $true; duration_ms = $duration; duration_scope = 'BLOCK'
        }
    }
    $kpi = @(foreach ($item in $Reference.kpi_centimes.PSObject.Properties) {
        $actual = & $measure "KPI $($item.Name)"
        $status = if ($null -eq $actual) { 'MISSING' } elseif ($actual -eq $item.Value) { 'PASS' } else { 'FAIL' }
        & $new ('KPI_' + $item.Name.Replace(' ', '_')) "KPI $($item.Name) en centimes" 'Primes' $item.Value $actual 'CRITICAL' $status
    })
    foreach ($item in $Reference.qualite.PSObject.Properties) {
        $rule = $item.Value
        $found = [regex]::Matches($EtlLog, $script:LogPrefix + '\[(PASS|FAIL|SKIP)\][ \t]+' + $item.Name + '\b')
        $status = if ($found.Count -eq 1) { $found[0].Groups[1].Value } else { 'MISSING' }
        if (@($rule.mesures).Count) {
            $values = @($rule.mesures | ForEach-Object { & $measure $_ })
            $actual = if ($values.Count -eq @($rule.mesures).Count) { [long]($values | Measure-Object -Sum).Sum }
        } elseif ($status -cin 'PASS', 'FAIL') {
            # DQ06 : nombre de totaux differents de la reference.
            $actual = [long]@($kpi | Where-Object { $_.status -cne 'PASS' }).Count
        } else { $actual = $null }
        & $new $item.Name $rule.nom $rule.table $rule.attendu $actual $rule.severite $status
    }
    $kpi
}

# Controle complet des QVD produits : presence, taille, lisibilite, date, schema,
# volume, relecture par QlikView, empreinte et ecart avec la version en service.
function Get-QvdControl([string]$QvdPath, [string]$EtlLog, $Reference, [datetime]$NotBeforeUtc, [string]$PreviousQvdPath) {
    foreach ($table in $Reference.tables.PSObject.Properties) {
        $name = $table.Name; $expected = $table.Value; $file = "$name.qvd"; $path = Join-Path $QvdPath $file
        $problems = @()
        $row = [ordered]@{
            file_name = $file; exists = (Test-Path -LiteralPath $path -PathType Leaf); size_bytes = $null; readable = $false
            record_count = $null; expected_record_count = $expected.lignes; field_count = $null; expected_field_count = @($expected.champs).Count
            schema_valid = $false; qlikview_record_count = $null; created_utc = $null; sha256 = $null
            previous_record_count = $null; delta_record_count = $null; generation_ms = $null; status = ''; problems = ''
        }
        if (!$row.exists) { $problems += "QVD absent : $file" }
        else {
            $row.size_bytes = (Get-Item -LiteralPath $path).Length
            $row.sha256 = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
            if (!$row.size_bytes) { $problems += "QVD vide : $file, 0 octet" }
            else {
                try {
                    $header = Read-QvdHeader $path
                    $row.readable = $true; $row.record_count = $header.Rows; $row.field_count = $header.Fields.Count
                    if (!$header.Rows) { $problems += "QVD vide : $file, 0 ligne" }
                    elseif ($header.Rows -ne $expected.lignes) { $problems += "$file : $($header.Rows) lignes, $($expected.lignes) attendues" }
                    $missing = @($expected.champs | Where-Object { $header.Fields -cnotcontains $_ })
                    $added = @($header.Fields | Where-Object { $expected.champs -cnotcontains $_ })
                    if ($missing.Count) { $problems += "$file : champs manquants $($missing -join ', ')" }
                    if ($added.Count) { $problems += "$file : champs non prevus $($added -join ', ')" }
                    $row.schema_valid = !$missing.Count -and !$added.Count
                    if ($header.CreatedUtc) { $row.created_utc = $header.CreatedUtc.ToString('yyyy-MM-ddTHH:mm:ssZ') }
                    # L'heure du QVD est a la seconde pres.
                    if (!$header.CreatedUtc -or $header.CreatedUtc -lt $NotBeforeUtc.AddSeconds(-2)) { $problems += "QVD ancien : $file n'a pas ete genere par ce rechargement" }
                } catch { $problems += "QVD illisible : $file" }
            }
        }
        $read = [regex]::Match($EtlLog, $script:LogPrefix + 'QVD LU ' + [regex]::Escape($name) + '[ \t]*:[ \t]*(\d+)[ \t]*:[ \t]*(\d+)[ \t]*:[ \t]*(\d+)[ \t]*\r?$')
        if ($read.Success) {
            $row.qlikview_record_count = [int]$read.Groups[1].Value
            if ($row.readable -and ($row.qlikview_record_count -ne $row.record_count -or [int]$read.Groups[2].Value -ne $row.field_count)) {
                $problems += "$file : non relu a l'identique par QlikView"
            }
        } elseif ($row.exists) { $problems += "$file : non relu par QlikView" }
        # Duree : du STORE a l'instruction suivante du log.
        $store = [regex]::Match($EtlLog, '(?m)^[ \t]*(\d{8}T\S+)[ \t]+\d+[ \t]+STORE ' + [regex]::Escape($name) + '\b(?:[^\r\n]*\r?\n)(?:[ \t]*\d{8}T\S+[ \t]+\d+[ \t]+INTO [^\r\n]*\r?\n)?[ \t]*(\d{8}T\S+)')
        if ($store.Success) { $row.generation_ms = [long]((ConvertFrom-QlikViewTime $store.Groups[2].Value) - (ConvertFrom-QlikViewTime $store.Groups[1].Value)).TotalMilliseconds }
        if ($PreviousQvdPath -and $row.readable) {
            try { $row.previous_record_count = (Read-QvdHeader (Join-Path $PreviousQvdPath $file)).Rows; $row.delta_record_count = $row.record_count - $row.previous_record_count } catch { }
        }
        $row.status = if ($problems.Count) { 'FAIL' } else { 'PASS' }
        $row.problems = $problems -join ' | '
        [pscustomobject]$row
    }
}

# Volumes reellement charges par le Reporting, compares a la reference.
function Get-ReportingControl([string]$ReportLog, $Reference) {
    foreach ($table in $Reference.tables.PSObject.Properties) {
        $pattern = '(?i)\\' + [regex]::Escape($table.Name) + '\.qvd\][^\r\n]*\r?\n[^\r\n]*\r?\n[ \t]*\S+[ \t]+(\d+)[ \t]+(?:lignes|lines)'
        $match = [regex]::Match($ReportLog, $pattern)
        $actual = if ($match.Success) { [long]$match.Groups[1].Value }
        [pscustomobject][ordered]@{
            control_id = 'VOL_' + $table.Name.ToUpperInvariant(); control_name = "Lignes de $($table.Name) chargees dans le Reporting"
            application = '02_Assurance_Reporting.qvw'; table_name = $table.Name
            expected_value = $table.Value.lignes; actual_value = $actual; delta = $(if ($null -ne $actual) { $actual - $table.Value.lignes })
            severity = 'CRITICAL'; status = $(if ($null -eq $actual) { 'MISSING' } elseif ($actual -eq $table.Value.lignes) { 'PASS' } else { 'FAIL' })
            blocking = $true; duration_ms = $null; duration_scope = ''
        }
    }
}

# Liste des controles prevus : ceux qui ne seront pas atteints restent visibles.
function Get-ControlPlan($Reference) {
    foreach ($item in @(Get-QualityControl '' $Reference) + @(Get-ReportingControl '' $Reference)) { $item.status = 'NOT_EXECUTED'; $item }
}
