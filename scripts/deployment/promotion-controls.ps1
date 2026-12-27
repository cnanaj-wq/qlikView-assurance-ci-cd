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
    return [pscustomobject]@{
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
