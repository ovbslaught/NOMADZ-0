# Inventory PLAYER-1 asset library.
# Run in PowerShell:  powershell -ExecutionPolicy Bypass -File inventory_player1.ps1
# Output: sorted table on screen + _INVENTORY.csv in the PLAYER-1 folder.

$root = "D:\WORMHOLE\NOMADZ-0\assets\PLAYER-1"
if (-not (Test-Path $root)) { Write-Host "NOT FOUND: $root"; exit 1 }

$rows = @()
$dirs = Get-ChildItem $root -Directory -ErrorAction SilentlyContinue
$i = 0
foreach ($d in $dirs) {
    $i++
    Write-Progress -Activity "Scanning PLAYER-1" -Status $d.Name -PercentComplete ([math]::Round($i / $dirs.Count * 100))
    $files = Get-ChildItem $d.FullName -Recurse -File -ErrorAction SilentlyContinue
    $models = @($files | Where-Object { $_.Extension -match '^\.(fbx|obj|blend|glb|gltf|dae|3ds|usd|usdz)$' })
    $tex = @($files | Where-Object { $_.Extension -match '^\.(png|jpg|jpeg|tga|bmp|dds|exr|hdr)$' })
    $audio = @($files | Where-Object { $_.Extension -match '^\.(wav|ogg|mp3|flac)$' })
    $sizeMB = [math]::Round((($files | Measure-Object Length -Sum).Sum / 1MB), 1)
    $modelNames = ($models | ForEach-Object { $_.Name }) -join '; '
    if ($modelNames.Length -gt 120) { $modelNames = $modelNames.Substring(0, 120) + '...' }
    $rows += [PSCustomObject]@{
        Folder   = $d.Name
        Files    = $files.Count
        SizeMB   = $sizeMB
        Models   = $models.Count
        ModelFiles = $modelNames
        Textures = $tex.Count
        Audio    = $audio.Count
    }
}
Write-Progress -Activity "Scanning PLAYER-1" -Completed

$rows | Sort-Object SizeMB -Descending | Format-Table Folder, Files, SizeMB, Models, Textures, Audio -AutoSize | Out-String -Width 200 | Write-Host
$csv = Join-Path $root "_INVENTORY.csv"
$rows | Sort-Object SizeMB -Descending | Export-Csv $csv -NoTypeInformation
Write-Host ""
Write-Host "Wrote $csv"
Write-Host ("Total: {0} folders, {1} files, {2} MB" -f $rows.Count, ($rows | Measure-Object Files -Sum).Sum, [math]::Round(($rows | Measure-Object SizeMB -Sum).Sum, 1))
