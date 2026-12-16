$ErrorActionPreference = 'Stop'
$canonical = 'C:\Users\NewUser\Documents\NOMADZ-0'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$reviewRoot = Join-Path $canonical ("integration_review\$stamp")
$manifestPath = Join-Path $canonical 'nomadz-integration-manifest.json'

$sources = [ordered]@{
  'solos-v9' = 'C:\Users\NewUser\Desktop\solos-v9-20261008-223445'
  'code-drop' = 'C:\Users\NewUser\Desktop\nomadz0_code_drop_20261202_0228-20261205T194448Z-1-001\nomadz0_code_drop_20261202_0228'
  'nomo-core' = 'F:\NOMO\NOMADZ-0'
  'nomo-merged' = 'F:\NOMO\NOMADZ-0_MERGED'
  'nomo-staging' = 'F:\NOMO\NOMADZ-0_STAGING'
  'cosmic-key' = 'F:\NOMO\NOMADZ-0-Cosmic-key\NOMADZ-0-Cosmic-key'
}

$excludeDirs = @('.git','.godot','logs','vault','99_ARCHIVE','bin','build','dist','node_modules','__pycache__')
$excludeExt = @('.zip','.7z','.rar','.exe','.dll','.pdb','.aar','.apk','.db','.sqlite','.sqlite3','.pyc','.import','.uid','.tmp','.lock')
$excludeNames = @('mcp-auth.json','keys n keys.txt','credentials.json','service-account.json','secrets.json','.env')
$descriptorNames = @('project.godot','export_presets.cfg')
$records = [System.Collections.Generic.List[object]]::new()

function Get-TargetRelative([string]$sourceKey, [string]$relative) {
  $relative = $relative -replace '\\','/'
  switch ($sourceKey) {
    'solos-v9' {
      if ($relative -eq 'project.godot' -or $relative -eq 'README.md' -or $relative -eq 'rebuild.sh') { return $null }
      return $relative
    }
    'code-drop' {
      if ($relative -eq 'export_presets.cfg') { return $null }
      return $relative
    }
    'nomo-core' {
      if ($relative.StartsWith('01_CORE/')) { return $relative.Substring(8) }
      if ($relative.StartsWith('02_ADDONS/')) { return $relative.Substring(10) }
      return $relative
    }
    'nomo-merged' {
      if ($relative.StartsWith('01_CORE/')) { return $relative.Substring(8) }
      if ($relative.StartsWith('02_ADDONS/')) { return $relative.Substring(10) }
      if ($relative.StartsWith('03_DOCS/')) { return ('docs/nomo-merged/' + $relative.Substring(8)) }
      if ($relative.StartsWith('04_TESTS/')) { return ('tests/nomo-merged/' + $relative.Substring(9)) }
      if ($relative.StartsWith('99_ARCHIVE/')) { return $null }
      if ($relative -eq 'MERGE_MANIFEST.json') { return 'docs/nomo-merged/MERGE_MANIFEST.json' }
      return $relative
    }
    'nomo-staging' {
      if ($relative.StartsWith('AUTOLOAD/')) { return ('autoloads/staging/' + $relative.Substring(9)) }
      return $relative
    }
    'cosmic-key' {
      if ($relative -eq 'project.godot') { return $null }
      if ($relative.StartsWith('scripts/gdscript/')) { return ('scripts/cosmic_key/' + $relative.Substring(17)) }
      if ($relative.StartsWith('scripts/python/')) { return ('tools/cosmic_key/' + $relative.Substring(15)) }
      if ($relative.StartsWith('scripts/typescript/')) { return ('tools/cosmic_key/' + $relative.Substring(19)) }
      if ($relative.StartsWith('scripts/rust/')) { return ('tools/cosmic_key/' + $relative.Substring(13)) }
      if ($relative.StartsWith('00_Core/')) { return ('docs/cosmic_key/00_Core/' + $relative.Substring(8)) }
      if ($relative.StartsWith('.github/')) { return ('docs/cosmic_key/.github/' + $relative.Substring(8)) }
      if ($relative.StartsWith('.rust/')) { return ('tools/cosmic_key/.rust/' + $relative.Substring(6)) }
      if ($relative.StartsWith('.vscode/')) { return ('docs/cosmic_key/.vscode/' + $relative.Substring(8)) }
      if ($relative.StartsWith('data/')) { return ('data/cosmic_key/' + $relative.Substring(5)) }
      if ($relative.StartsWith('docs/')) { return ('docs/cosmic_key/' + $relative.Substring(5)) }
      if ($relative.StartsWith('ConnectionStatePlugin/')) { return ('addons/ConnectionStatePlugin_cosmic_key/' + $relative.Substring(23)) }
      if ($relative.StartsWith('vault/')) { return $null }
      if ($relative.StartsWith('logs/')) { return $null }
      if ($relative -match '^\d+\.png(\.import)?$') { return ('assets/cosmic_key/' + $relative) }
      if ($relative -match '^(Control3Dicon|LaserBeam_Icon)\.') { return ('assets/cosmic_key/' + $relative) }
      if ($relative -match '\.gd$') { return ('scripts/cosmic_key/' + $relative) }
      return ('docs/cosmic_key/' + $relative)
    }
  }
  return $relative
}

New-Item -ItemType Directory -Force -Path $reviewRoot | Out-Null
foreach ($entry in $sources.GetEnumerator()) {
  $sourceKey = $entry.Key
  $sourceRoot = $entry.Value
  if (-not (Test-Path -LiteralPath $sourceRoot -PathType Container)) {
    $records.Add([pscustomobject]@{source=$sourceKey; sourcePath=$sourceRoot; relative=''; target=''; status='source-missing'; reason='Source root not found'})
    continue
  }
  $files = @(Get-ChildItem -LiteralPath $sourceRoot -File -Recurse -Force -ErrorAction SilentlyContinue)
  foreach ($file in $files) {
    $relative = $file.FullName.Substring($sourceRoot.Length).TrimStart('\','/') -replace '\\','/'
    $parts = $relative.Split('/')
    $excludedDir = $false
    foreach ($part in $parts) { if ($excludeDirs -contains $part) { $excludedDir = $true; break } }
    $reason = $null
    if ($excludedDir) { $reason = 'opaque-or-generated-directory' }
    elseif ($excludeNames -contains $file.Name) { $reason = 'sensitive-file-name' }
    elseif ($excludeExt -contains $file.Extension.ToLowerInvariant()) { $reason = 'generated-or-binary-extension' }
    elseif ($file.Length -ge 100MB) { $reason = 'oversized-binary-or-opaque-file' }
    $targetRelative = Get-TargetRelative $sourceKey $relative
    if ($null -eq $targetRelative) { $reason = if ($reason) { $reason } else { 'project-descriptor-or-archive-kept-out-of-canonical-root' } }
    if ($reason) {
      $reviewPath = Join-Path $reviewRoot (Join-Path $sourceKey $relative)
      New-Item -ItemType Directory -Force -Path (Split-Path -Parent $reviewPath) | Out-Null
      Copy-Item -LiteralPath $file.FullName -Destination $reviewPath -Force
      $records.Add([pscustomobject]@{source=$sourceKey; sourcePath=$file.FullName; relative=$relative; target=''; status='review-preserved'; reason=$reason})
      continue
    }
    $targetPath = Join-Path $canonical ($targetRelative -replace '/','\')
    if (Test-Path -LiteralPath $targetPath -PathType Container) {
      $reviewPath = Join-Path $reviewRoot (Join-Path $sourceKey $relative)
      New-Item -ItemType Directory -Force -Path (Split-Path -Parent $reviewPath) | Out-Null
      Copy-Item -LiteralPath $file.FullName -Destination $reviewPath -Force
      $records.Add([pscustomobject]@{source=$sourceKey; sourcePath=$file.FullName; relative=$relative; target=$targetRelative; status='conflict-target-directory'; reason='Canonical target is a directory'})
      continue
    }
    if (Test-Path -LiteralPath $targetPath -PathType Leaf) {
      $srcHash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
      $dstHash = (Get-FileHash -LiteralPath $targetPath -Algorithm SHA256).Hash
      if ($srcHash -eq $dstHash) {
        $records.Add([pscustomobject]@{source=$sourceKey; sourcePath=$file.FullName; relative=$relative; target=$targetRelative; status='identical-existing'; reason='SHA-256 identical'})
      } else {
        $reviewPath = Join-Path $reviewRoot (Join-Path $sourceKey $relative)
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $reviewPath) | Out-Null
        Copy-Item -LiteralPath $file.FullName -Destination $reviewPath -Force
        $records.Add([pscustomobject]@{source=$sourceKey; sourcePath=$file.FullName; relative=$relative; target=$targetRelative; status='conflict-preserved'; reason='Canonical file differs; source copy stored for review'})
      }
      continue
    }
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $targetPath) | Out-Null
    Copy-Item -LiteralPath $file.FullName -Destination $targetPath
    $readHash = (Get-FileHash -LiteralPath $targetPath -Algorithm SHA256).Hash
    $srcHash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
    $status = if ($readHash -eq $srcHash) { 'integrated-readback-verified' } else { 'integrated-readback-mismatch' }
    $records.Add([pscustomobject]@{source=$sourceKey; sourcePath=$file.FullName; relative=$relative; target=$targetRelative; status=$status; reason='Unique compatible path'})
  }
}

$manifest = [pscustomobject]@{
  generatedAt = (Get-Date).ToString('o')
  canonicalRoot = $canonical
  reviewRoot = $reviewRoot
  policy = [pscustomobject]@{ noSilentOverwrite=$true; noDeletion=$true; noProjectDescriptorMerge=$true; excludedSensitiveAndOpaque=$true }
  sources = $sources
  summary = [pscustomobject]@{
    total = $records.Count
    integrated = @($records | Where-Object status -eq 'integrated-readback-verified').Count
    identical = @($records | Where-Object status -eq 'identical-existing').Count
    conflicts = @($records | Where-Object status -like 'conflict-*').Count
    reviewPreserved = @($records | Where-Object status -eq 'review-preserved').Count
    failures = @($records | Where-Object status -like '*mismatch*' -or status -eq 'source-missing').Count
  }
  records = $records
}
$manifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $manifestPath -Encoding UTF8
$readback = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ($readback.summary.total -ne $records.Count) { throw 'Manifest read-back count mismatch.' }
Write-Output ("MANIFEST=$manifestPath")
Write-Output ("REVIEW_ROOT=$reviewRoot")
Write-Output ("TOTAL=$($readback.summary.total) INTEGRATED=$($readback.summary.integrated) IDENTICAL=$($readback.summary.identical) CONFLICTS=$($readback.summary.conflicts) REVIEW=$($readback.summary.reviewPreserved) FAILURES=$($readback.summary.failures)")
