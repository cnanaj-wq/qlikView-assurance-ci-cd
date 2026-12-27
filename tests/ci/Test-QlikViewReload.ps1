# Tests de qlikview-reload.ps1 avec un faux Qv.exe : aucune licence necessaire.
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\ci\Test-QlikViewReload.ps1
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot '..\..\scripts\deployment\qlikview-reload.ps1')

$work = Join-Path ([IO.Path]::GetTempPath()) ('qv test ' + [guid]::NewGuid().ToString('N'))
$summary = $env:GITHUB_STEP_SUMMARY
$failed = 0
New-Item -ItemType Directory -Path $work | Out-Null
try {
    # Le nom du document choisit le comportement du simulateur.
    $exe = Join-Path $work 'FakeQv.exe'
    Add-Type -OutputType WindowsApplication -OutputAssembly $exe -ReferencedAssemblies 'System.Windows.Forms' -TypeDefinition @'
using System; using System.IO; using System.Text; using System.Threading; using System.Windows.Forms;
static class FakeQv {
    static int Main(string[] args) {
        string app = args[1], log = app + ".log", mode = Path.GetFileNameWithoutExtension(app);
        if (args[0] != "/r") return 9;
        string end = "20260101T000000.000+0100      Ex" + (char)0xE9 + "cution termin" + (char)0xE9 + "e.\r\n";
        string line = "20260101T000000.000+0100 0001 ENVIRONMENT : DEV\r\n";
        switch (mode) {
            case "ok": File.WriteAllText(log, line + end, new UTF8Encoding(true)); return 0;
            case "ok_sans_bom": File.WriteAllText(log, line + end, new UTF8Encoding(false)); return 0;
            case "lent": File.WriteAllText(log, line); Thread.Sleep(5000); File.AppendAllText(log, end); return 0;
            case "code": File.WriteAllText(log, line + end); return 3;
            case "sans_log": return 0;
            case "tronque": File.WriteAllText(log, line); return 0;
            case "fenetre": MessageBox.Show("Autoriser la macro ?", "QlikView test"); return 0;
            case "script_bloque": File.WriteAllText(log, line); Thread.Sleep(60000); return 0;
            case "fermeture_bloquee": File.WriteAllText(log, line + end); Thread.Sleep(60000); return 0;
        }
        return 8;
    }
}
'@
    function New-Document([string]$Name, [string]$Content = 'qvw') {
        $path = Join-Path $work "$Name.qvw"
        [IO.File]::WriteAllText($path, $Content)
        return $path
    }
    function Test-Case([string]$Name, [scriptblock]$Body) {
        try { & $Body; Write-Host "[PASS] $Name" }
        catch { $script:failed++; Write-Host "::error::[FAIL] $Name : $($_.Exception.Message)" }
    }
    function Assert-Fails([string]$Document, [string[]]$Expected, [int]$Open = 3, [int]$Total = 6) {
        $message = $null
        try { $null = Invoke-QlikViewReload -Path $Document -Executable $exe -OpenTimeoutSeconds $Open -TimeoutSeconds $Total 6>$null }
        catch { $message = $_.Exception.Message }
        if (!$message) { throw 'une erreur etait attendue' }
        foreach ($text in $Expected) { if (!$message.Contains($text)) { throw "texte absent : '$text' dans : $message" } }
        if (Get-Process -Name 'FakeQv' -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe }) { throw 'processus laisse actif' }
    }
    $env:GITHUB_STEP_SUMMARY = Join-Path $work 'summary.md'

    Test-Case 'Rechargement reussi : renvoie uniquement le log' {
        $log = Invoke-QlikViewReload -Path (New-Document 'ok') -Executable $exe
        if ($log -isnot [string] -or $log -notmatch 'ENVIRONMENT : DEV') { throw 'log incorrect' }
    }
    Test-Case 'Log sans BOM accepte' { $null = Invoke-QlikViewReload -Path (New-Document 'ok_sans_bom') -Executable $exe }
    Test-Case 'Script lent mais actif : pas arrete par le delai d''ouverture' {
        $null = Invoke-QlikViewReload -Path (New-Document 'lent') -Executable $exe -OpenTimeoutSeconds 2 -TimeoutSeconds 30
    }
    Test-Case 'Ancien log : ne valide pas un nouveau rechargement' {
        $doc = New-Document 'sans_log'
        [IO.File]::WriteAllText("$doc.log", 'Execution finished.')
        Assert-Fails $doc 'sans_log', 'sans creer de log'
    }
    Test-Case 'Code retour non nul' { Assert-Fails (New-Document 'code') 'code', 'le code 3' }
    Test-Case 'Script interrompu' { Assert-Fails (New-Document 'tronque') 'tronque', 'interrompu', 'ENVIRONMENT : DEV' }
    Test-Case 'Fenetre a l''ouverture : document, phase et texte affiches' {
        Assert-Fails (New-Document 'fenetre') 'fenetre bloque', 'OUVERTURE', 'Autoriser la macro ?'
    }
    Test-Case 'Blocage pendant le script' { Assert-Fails (New-Document 'script_bloque') 'script_bloque', 'Phase   : SCRIPT', 'ENVIRONMENT : DEV' }
    Test-Case 'Blocage a la fermeture' { Assert-Fails (New-Document 'fermeture_bloquee') 'fermeture_bloquee', 'ENREGISTREMENT ou FERMETURE' }
    Test-Case 'Document absent' { Assert-Fails (Join-Path $work 'absent.qvw') 'absent', 'introuvable' }
    Test-Case 'Document vide' { Assert-Fails (New-Document 'vide' '') 'vide', 'document vide' }
    Test-Case 'Resume GitHub alimente' {
        if ((Get-Content -LiteralPath $env:GITHUB_STEP_SUMMARY -Raw) -notmatch 'Echec QlikView : fenetre') { throw 'resume absent' }
    }
    Test-Case 'Comparaison des sources' {
        $previous = Join-Path $work 'source.sha256'
        $a = ('A' * 64) + '  app\un.qvw'; $b = ('B' * 64) + '  app\deux.qvw'; $c = ('C' * 64) + '  app\deux.qvw'
        Set-Content -LiteralPath $previous -Value $a, $b -Encoding ASCII
        $output = (Show-QlikViewSourceChange @($a, $c) $previous 6>&1 | Out-String)
        if ($output -notmatch 'deux\.qvw' -or $output -match 'un\.qvw') { throw "resultat inattendu : $output" }
        if ((Show-QlikViewSourceChange @($a, $b) $previous 6>&1 | Out-String) -notmatch 'identiques') { throw 'identique non detecte' }
        Show-QlikViewSourceChange @($a) '' 6>&1 | Out-Null
    }
} finally {
    $env:GITHUB_STEP_SUMMARY = $summary
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
if ($failed) { Write-Host "TESTS RECHARGEMENT : FAIL ($failed)"; exit 1 }
Write-Host 'TESTS RECHARGEMENT : PASS'
exit 0
