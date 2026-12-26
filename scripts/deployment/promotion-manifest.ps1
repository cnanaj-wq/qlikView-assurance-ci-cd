# Insert immediately after deploy.json creation, before Directory.Move($work,$release).
$manifest = Join-Path $work 'release.sha256'
if (Test-Path -LiteralPath $manifest) { throw 'Manifest already exists' }
$entries = foreach ($file in Get-ChildItem -LiteralPath $work -Recurse -File -Force) {
    Assert-Plain $file.FullName
    $rel = $file.FullName.Substring($work.Length + 1)
    "$( (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash )  $rel"
}
$entries | Sort-Object | Set-Content -LiteralPath $manifest -Encoding ASCII
