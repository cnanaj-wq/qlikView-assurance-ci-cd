# Fonctions de rechargement QlikView partagees par les workflows.
# Compatible Windows PowerShell 5.1. Garder ce fichier en ASCII (pas d'accents).

# Textes des fenetres ouvertes par un processus. Le runner est un service :
# une boite de dialogue y est invisible, seul son texte permet de comprendre.
function Get-QlikViewWindowText([int]$ProcessId) {
    try {
        if (-not ('QlikCi.Windows' -as [type])) {
            Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
namespace QlikCi {
    public static class Windows {
        delegate bool EnumProc(IntPtr handle, IntPtr param);
        [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc callback, IntPtr param);
        [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr parent, EnumProc callback, IntPtr param);
        [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr handle);
        [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr handle, out uint processId);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        static extern IntPtr SendMessageTimeout(IntPtr handle, uint message, IntPtr size, StringBuilder text, uint flags, uint timeout, out IntPtr result);
        static void Read(IntPtr handle, List<string> found) {
            var text = new StringBuilder(512);
            IntPtr result;
            // WM_GETTEXT, SMTO_ABORTIFHUNG, 200 ms : ne jamais attendre une fenetre figee.
            SendMessageTimeout(handle, 0x000D, (IntPtr)text.Capacity, text, 0x0002, 200, out result);
            string value = text.ToString().Trim();
            if (value.Length > 0 && !found.Contains(value) && found.Count < 40) found.Add(value);
        }
        public static string[] GetTexts(int processId) {
            var found = new List<string>();
            EnumWindows(delegate(IntPtr handle, IntPtr param) {
                uint owner;
                GetWindowThreadProcessId(handle, out owner);
                if (owner == (uint)processId && IsWindowVisible(handle)) {
                    Read(handle, found);
                    EnumChildWindows(handle, delegate(IntPtr child, IntPtr p) {
                        if (IsWindowVisible(child)) Read(child, found);
                        return true;
                    }, IntPtr.Zero);
                }
                return true;
            }, IntPtr.Zero);
            return found.ToArray();
        }
    }
}
'@
        }
        return @([QlikCi.Windows]::GetTexts($ProcessId))
    } catch {
        return @("(lecture des fenetres impossible : $($_.Exception.Message))")
    }
}

# QlikView peut encore ecrire dans son log : ouverture en lecture partagee.
function Read-QlikViewLog([string]$Path) {
    if (!(Test-Path -LiteralPath $Path -PathType Leaf)) { return '' }
    $stream = New-Object IO.FileStream($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]'ReadWrite,Delete'))
    try {
        $reader = New-Object IO.StreamReader($stream, [Text.Encoding]::UTF8, $true)
        return $reader.ReadToEnd()
    } finally { $stream.Dispose() }
}

# Message rouge dans GitHub Actions et ligne dans le resume du run.
function Write-QlikViewFailure([string]$Document, [string]$Message) {
    $escaped = $Message.Replace('%', '%25').Replace("`r", '%0D').Replace("`n", '%0A')
    Write-Host "::error title=QlikView $Document::$escaped"
    if ($env:GITHUB_STEP_SUMMARY) {
        $fence = '```'
        "### Echec QlikView : $Document`n`n$fence`n$Message`n$fence`n" |
            Out-File -FilePath $env:GITHUB_STEP_SUMMARY -Encoding utf8 -Append
    }
}

# Recharge un document et renvoie son log. Leve une erreur qui nomme le document,
# la phase bloquee et la cause visible. Arrete uniquement le processus lance ici.
function Invoke-QlikViewReload {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [string]$Executable = 'C:\Program Files\QlikView\Qv.exe',
        # Delai maximal entre le lancement et la creation du log de script.
        [int]$OpenTimeoutSeconds = 120,
        # Delai maximal total du rechargement.
        [int]$TimeoutSeconds = 300
    )
    $document = [IO.Path]::GetFileNameWithoutExtension($Path)
    $logPath = "$Path.log"
    $endPattern = '(?i)(Ex.cution termin.e|Execution finished)\.?\s*$'
    $fail = {
        param($message)
        Write-QlikViewFailure $document $message
        throw $message
    }

    if (!(Test-Path -LiteralPath $Executable -PathType Leaf)) { & $fail "$document : QlikView introuvable ($Executable)" }
    if (!(Test-Path -LiteralPath $Path -PathType Leaf)) { & $fail "$document : document introuvable ($Path)" }
    if ((Get-Item -LiteralPath $Path).Length -le 0) { & $fail "$document : document vide ($Path)" }
    $hash = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash

    # Un ancien log ne doit jamais valider un nouveau rechargement.
    if (Test-Path -LiteralPath $logPath) { Remove-Item -LiteralPath $logPath -Force }

    Write-Host "[RELOAD] $document (SHA256 $($hash.Substring(0, 12)))"
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $process = Start-Process -FilePath $Executable -ArgumentList ('/r "' + $Path + '"') `
        -WorkingDirectory ([IO.Path]::GetDirectoryName($Path)) -PassThru
    # Conserver le handle, sinon ExitCode peut etre vide sous PowerShell 5.1.
    $null = $process.Handle

    try {
        $blocked = $null
        while (!$process.WaitForExit(500)) {
            $elapsed = $clock.Elapsed.TotalSeconds
            if ($elapsed -ge $TimeoutSeconds) { $blocked = "delai total de $TimeoutSeconds s depasse"; break }
            if ($elapsed -ge $OpenTimeoutSeconds -and !(Test-Path -LiteralPath $logPath)) {
                $blocked = "aucun log apres $OpenTimeoutSeconds s"; break
            }
        }

        if ($blocked) {
            $log = Read-QlikViewLog $logPath
            $phase = if (!(Test-Path -LiteralPath $logPath)) {
                "OUVERTURE du document : le script n'a pas demarre. Verifier fenetre, macro, declencheur, licence."
            } elseif ($log -match $endPattern) {
                'ENREGISTREMENT ou FERMETURE : le script est termine. Verifier declencheur OnPostReload, macro, alerte.'
            } else {
                "SCRIPT : arret pendant l'execution. Voir les dernieres lignes du log."
            }
            $windows = @(Get-QlikViewWindowText $process.Id)
            $lines = @(
                "$document bloque ($blocked, PID $($process.Id))",
                "Phase   : $phase",
                "Fichier : SHA256 $hash",
                ('Fenetres: ' + $(if ($windows.Count) { $windows -join ' | ' } else { 'aucun texte lisible' }))
            )
            if ($log) {
                $lines += 'Fin du log :'
                $lines += @($log.TrimEnd() -split '\r?\n' | Select-Object -Last 8)
            }
            & $fail ($lines -join "`n")
        }

        if ($process.ExitCode -ne 0) { & $fail "$document : QlikView a rendu le code $($process.ExitCode)" }
        $log = Read-QlikViewLog $logPath
        if (!$log) { & $fail "$document : QlikView s'est ferme sans creer de log. Verifier l'option de generation du log dans le document." }
        if ($log -notmatch $endPattern) {
            $tail = @($log.TrimEnd() -split '\r?\n' | Select-Object -Last 8) -join "`n"
            & $fail "$document : script interrompu avant la fin.`nFin du log :`n$tail"
        }
        Write-Host ('[PASS] {0} recharge en {1:N1} s' -f $document, $clock.Elapsed.TotalSeconds)
        return $log
    } finally {
        # Ne jamais laisser le Qv.exe lance ici en arriere-plan.
        if (!$process.HasExited) {
            try {
                $process.Kill()
                if ($process.WaitForExit(10000)) { Write-Host "[STOP] Qv.exe PID $($process.Id) arrete" }
                else { Write-Host "::warning::Qv.exe PID $($process.Id) toujours actif apres l'arret" }
            } catch { Write-Host "::warning::Arret de Qv.exe PID $($process.Id) impossible : $($_.Exception.Message)" }
        }
        $process.Dispose()
    }
}

# Affiche les fichiers modifies depuis la derniere livraison reussie.
function Show-QlikViewSourceChange([string[]]$Current, [string]$PreviousFile) {
    if (!$PreviousFile -or !(Test-Path -LiteralPath $PreviousFile -PathType Leaf)) {
        Write-Host '[INFO] Pas de livraison precedente a comparer'
        return
    }
    $previous = @(Get-Content -LiteralPath $PreviousFile)
    $changed = @($Current | Where-Object { $previous -cnotcontains $_ })
    if (!$changed.Count) { Write-Host '[INFO] Sources identiques a la livraison en service'; return }
    foreach ($line in $changed) {
        Write-Host "[MODIFIE] $($line.Substring(66)) (SHA256 $($line.Substring(0, 12))) depuis la livraison en service"
    }
}
