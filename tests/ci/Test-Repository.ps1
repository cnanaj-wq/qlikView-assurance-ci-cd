# Controles du depot, sans QlikView. Utilisable en local avant un commit :
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\ci\Test-Repository.ps1
param([string]$Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$errors = New-Object 'System.Collections.Generic.List[string]'
function Add-Failure([string]$Message) {
    $errors.Add($Message)
    Write-Host "::error::$Message"
}

# 1. Fichiers livres par le workflow de promotion : une seule liste, lue dans le YAML.
$promotion = Join-Path $Root '.github\workflows\qlikview-promotion.yml'
$yaml = [IO.File]::ReadAllText($promotion)
$match = [regex]::Match($yaml, '(?m)^\s*\$payload = @\((.+)\)\s*$')
if (!$match.Success) { throw 'Liste $payload introuvable dans qlikview-promotion.yml' }
$payload = @([regex]::Matches($match.Groups[1].Value, "'([^']+)'") | ForEach-Object { $_.Groups[1].Value })
$required = $payload + @('scripts\deployment\promotion-manifest.ps1', 'scripts\deployment\qlikview-reload.ps1', 'scripts\deployment\promotion-controls.ps1', 'scripts\deployment\operations-log.ps1')
foreach ($rel in $required) {
    $path = Join-Path $Root $rel
    if (!(Test-Path -LiteralPath $path -PathType Leaf)) { Add-Failure "Fichier manquant : $rel"; continue }
    if ((Get-Item -LiteralPath $path).Length -le 0) { Add-Failure "Fichier vide : $rel"; continue }
    if ($rel -notlike '*.qvw' -and [string]::IsNullOrWhiteSpace([IO.File]::ReadAllText($path))) { Add-Failure "Fichier vide : $rel"; continue }
    Write-Host "[PASS] $rel"
}

# 2. Tout script .qvs doit etre livre, sinon il manquerait en production.
foreach ($folder in 'scripts', 'tests') {
    foreach ($file in Get-ChildItem -LiteralPath (Join-Path $Root $folder) -Recurse -File -Filter '*.qvs') {
        $rel = $file.FullName.Substring($Root.TrimEnd('\').Length + 1)
        # L'application Observability n'est pas promue : elle surveille la chaine.
        if ($rel -like 'scripts\observability\*') { continue }
        if ($payload -notcontains $rel) { Add-Failure "Script absent de la livraison (`$payload) : $rel" }
    }
}

# 3. La promotion remplace cette ligne : elle doit exister une seule fois.
$config = Join-Path $Root 'scripts\00_config\00_environnement.qvs'
if (Test-Path -LiteralPath $config) {
    $count = [regex]::Matches([IO.File]::ReadAllText($config), '(?m)^SET vEnvironment = DEV;[ \t]*(?=\r?$)').Count
    if ($count -ne 1) { Add-Failure "00_environnement.qvs : 'SET vEnvironment = DEV;' attendu une fois, trouve $count" }
    else { Write-Host '[PASS] Environnement source DEV' }
}

# 4. Syntaxe PowerShell : fichiers .ps1 et blocs run des workflows.
function Test-Syntax([string]$Name, [string]$Code) {
    $tokens = $null; $parseErrors = $null
    [void][Management.Automation.Language.Parser]::ParseInput($Code, [ref]$tokens, [ref]$parseErrors)
    foreach ($e in $parseErrors) { Add-Failure "Syntaxe $Name ligne $($e.Extent.StartLineNumber) : $($e.Message)" }
    if (!$parseErrors) { Write-Host "[PASS] Syntaxe $Name" }
}
foreach ($folder in 'scripts', 'tests') {
    foreach ($file in Get-ChildItem -LiteralPath (Join-Path $Root $folder) -Recurse -File -Filter '*.ps1') {
        $text = [IO.File]::ReadAllText($file.FullName)
        # Sans BOM, Windows PowerShell 5.1 lit mal les accents.
        if ($text -match '[^\x00-\x7F]') { Add-Failure "Caractere non ASCII dans $($file.Name)" }
        Test-Syntax $file.Name $text
    }
}
foreach ($file in Get-ChildItem -LiteralPath (Join-Path $Root '.github\workflows') -File -Filter '*.yml') {
    $lines = [IO.File]::ReadAllText($file.FullName) -split '\r?\n'
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -notmatch '^(\s*)(?:- )?run:\s*\|\s*$') { continue }
        $indent = $Matches[1].Length; $start = $i + 1; $block = @()
        while ($i + 1 -lt $lines.Count -and ($lines[$i + 1].Trim() -eq '' -or ($lines[$i + 1].Length - $lines[$i + 1].TrimStart().Length) -gt $indent)) {
            $i++; $block += $lines[$i]
        }
        Test-Syntax "$($file.Name):$($start + 1)" ($block -join "`n")
    }
}

# 5. Marqueurs de fusion oublies.
foreach ($file in Get-ChildItem -LiteralPath (Join-Path $Root 'scripts'), (Join-Path $Root 'tests'), (Join-Path $Root '.github') -Recurse -File) {
    if ([IO.File]::ReadAllText($file.FullName) -match '(?m)^(<{7}|>{7}) ') { Add-Failure "Conflit de fusion non resolu : $($file.Name)" }
}

# 6. Donnees generees et secrets : seulement si Git est disponible.
if ((Get-Command git -ErrorAction SilentlyContinue) -and (Test-Path -LiteralPath (Join-Path $Root '.git'))) {
    $tracked = @(git -C $Root ls-files)
    if ($LASTEXITCODE -ne 0) { Add-Failure 'Lecture des fichiers Git impossible' }
    foreach ($rel in $tracked) {
        if ($rel -match '(?i)(\.qvd|\.qvx|\.log|\.pem|\.pfx|(^|/)\.env(\.(?!example$)[^/]+)?)$') { Add-Failure "Fichier a ne pas versionner : $rel" }
    }
}

if ($errors.Count) { Write-Host "QUALITY GATE : FAIL ($($errors.Count))"; exit 1 }
Write-Host 'QUALITY GATE : PASS'
exit 0
