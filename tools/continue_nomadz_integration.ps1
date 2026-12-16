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
$excludedDirs = @('.git','.godot','logs','vault','99_ARCHIVE','bin','build','dist','node_modules','__pycache__')
$excludedExt = @('.zip','.7z','.rar','.exe','.dll','.pdb','.aar','.apk','.db','.sqlite','.sqlite3','.pyc','.import','.uid','.tmp','.lock')
$excludedNames = @('mcp-auth.json','keys n keys.txt','credentials.json','service-account.json','secrets.json','.env')
$reserved = @('CON','PRN','AUX','NUL') + (1..9 | ForEach-Object { "COM$_"; "LPT$_" })
$records = [System.Collections.Generic.List[object]]::new()
function Is-Reserved([string]$name) { $base = [IO.Path]::GetFileNameWithoutExtension($name).ToUpperInvariant(); return $reserved -contains $base }
function Has-ReservedSegment([string]$relative) {
  foreach ($segment in (($relative -replace '\\','/').Split('/'))) { if (Is-Reserved $segment) { return $true } }
  return $false
}
function Safe-ReviewPath([string]$sourceKey,[string]$relative) {
  $segments = ($relative -replace '\\','/').Split('/')
  $safeSegments = foreach ($seg in $segments) { if (Is-Reserved $seg) { '__reserved_' + $seg } else { $seg } }
  return Join-Path $reviewRoot (Join-Path $sourceKey ($safeSegments -join '\'))
}
function Target-Relative([string]$key,[string]$rel) {
  $r = $rel -replace '\\','/'
  switch ($key) {
    'solos-v9' { if ($r -in @('project.godot','README.md','rebuild.sh')) { return $null }; return $r }
    'code-drop' { if ($r -eq 'export_presets.cfg') { return $null }; return $r }
    'nomo-core' { if ($r.StartsWith('01_CORE/')) { return $r.Substring(8) }; if ($r.StartsWith('02_ADDONS/')) { return $r.Substring(10) }; return $r }
    'nomo-merged' { if ($r.StartsWith('01_CORE/')) { return $r.Substring(8) }; if ($r.StartsWith('02_ADDONS/')) { return $r.Substring(10) }; if ($r.StartsWith('03_DOCS/')) { return 'docs/nomo-merged/' + $r.Substring(8) }; if ($r.StartsWith('04_TESTS/')) { return 'tests/nomo-merged/' + $r.Substring(9) }; if ($r.StartsWith('99_ARCHIVE/')) { return $null }; if ($r -eq 'MERGE_MANIFEST.json') { return 'docs/nomo-merged/MERGE_MANIFEST.json' }; return $r }
    'nomo-staging' { if ($r.StartsWith('AUTOLOAD/')) { return 'autoloads/staging/' + $r.Substring(9) }; return $r }
    'cosmic-key' {
      if ($r -eq 'project.godot') { return $null }
      if ($r.StartsWith('scripts/gdscript/')) { return 'scripts/cosmic_key/' + $r.Substring(17) }
      if ($r.StartsWith('scripts/python/')) { return 'tools/cosmic_key/' + $r.Substring(15) }
      if ($r.StartsWith('scripts/typescript/')) { return 'tools/cosmic_key/' + $r.Substring(19) }
      if ($r.StartsWith('scripts/rust/')) { return 'tools/cosmic_key/' + $r.Substring(13) }
      if ($r.StartsWith('00_Core/')) { return 'docs/cosmic_key/00_Core/' + $r.Substring(8) }
      if ($r.StartsWith('.github/')) { return 'docs/cosmic_key/.github/' + $r.Substring(8) }
      if ($r.StartsWith('.rust/')) { return 'tools/cosmic_key/.rust/' + $r.Substring(6) }
      if ($r.StartsWith('.vscode/')) { return 'docs/cosmic_key/.vscode/' + $r.Substring(8) }
      if ($r.StartsWith('data/')) { return 'data/cosmic_key/' + $r.Substring(5) }
      if ($r.StartsWith('docs/')) { return 'docs/cosmic_key/' + $r.Substring(5) }
      if ($r.StartsWith('ConnectionStatePlugin/')) { return 'addons/ConnectionStatePlugin_cosmic_key/' + $r.Substring(22) }
      if ($r.StartsWith('vault/') -or $r.StartsWith('logs/')) { return $null }
      if ($r -match '^\d+\.png(\.import)?$' -or $r -match '^(Control3Dicon|LaserBeam_Icon)\.') { return 'assets/cosmic_key/' + $r }
      if ($r -match '\.gd$') { return 'scripts/cosmic_key/' + $r }
      return 'docs/cosmic_key/' + $r
    }
  }
}
New-Item -ItemType Directory -Force -Path $reviewRoot | Out-Null
foreach ($entry in $sources.GetEnumerator()) {
  $key = $entry.Key; $root = $entry.Value
  if (-not (Test-Path -LiteralPath $root -PathType Container)) { $records.Add([pscustomobject]@{source=$key;relative='';target='';status='source-missing';reason='Source root not found'}); continue }
  foreach ($file in @(Get-ChildItem -LiteralPath $root -File -Recurse -Force -ErrorAction SilentlyContinue)) {
    $rel = $file.FullName.Substring($root.Length).TrimStart('\','/') -replace '\\','/'
    $parts = $rel.Split('/')
    $reason = $null
    if (@($parts | Where-Object { $excludedDirs -contains $_ }).Count -gt 0) { $reason='opaque-or-generated-directory' }
    elseif ($excludedNames -contains $file.Name) { $reason='sensitive-file-name' }
    elseif ($excludedExt -contains $file.Extension.ToLowerInvariant()) { $reason='generated-or-binary-extension' }
    elseif ($file.Length -ge 100MB) { $reason='oversized-opaque-file' }
    elseif (@($parts | Where-Object { Is-Reserved $_ }).Count -gt 0) { $reason='windows-reserved-device-name' }
    $targetRel = Target-Relative $key $rel
    if ($null -eq $targetRel -and -not $reason) { $reason='project-descriptor-or-archive-kept-out-of-canonical-root' }
    if (-not $reason -and (Has-ReservedSegment $targetRel)) { $reason='windows-reserved-target-name' }
    if ($reason) {
      $rp = Safe-ReviewPath $key $rel; New-Item -ItemType Directory -Force -Path (Split-Path -Parent $rp) | Out-Null
      try {
        if (-not (Test-Path -LiteralPath $rp -PathType Leaf)) { Copy-Item -LiteralPath $file.FullName -Destination $rp -ErrorAction Stop }
        $reviewStatus = 'review-preserved'
        $reviewReason = $reason
      } catch {
        $reviewStatus = 'review-recorded-only'
        $reviewReason = $reason + '; source could not be copied safely: ' + $_.Exception.Message
      }
      $records.Add([pscustomobject]@{source=$key;sourcePath=$file.FullName;relative=$rel;target='';status=$reviewStatus;reason=$reviewReason}); continue
    }
    $target = Join-Path $canonical ($targetRel -replace '/','\')
    if (Test-Path -LiteralPath $target -PathType Container) {
      $rp=Safe-ReviewPath $key $rel; New-Item -ItemType Directory -Force -Path (Split-Path -Parent $rp) | Out-Null; if (-not (Test-Path -LiteralPath $rp -PathType Leaf)) { Copy-Item -LiteralPath $file.FullName -Destination $rp }
      $records.Add([pscustomobject]@{source=$key;sourcePath=$file.FullName;relative=$rel;target=$targetRel;status='conflict-target-directory';reason='Canonical target is a directory'}); continue
    }
    if (Test-Path -LiteralPath $target -PathType Leaf) {
      $same = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash -eq (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
      if ($same) { $records.Add([pscustomobject]@{source=$key;sourcePath=$file.FullName;relative=$rel;target=$targetRel;status='identical-existing';reason='SHA-256 identical'}) }
      else { $rp=Safe-ReviewPath $key $rel; New-Item -ItemType Directory -Force -Path (Split-Path -Parent $rp) | Out-Null; if (-not (Test-Path -LiteralPath $rp -PathType Leaf)) { Copy-Item -LiteralPath $file.FullName -Destination $rp }; $records.Add([pscustomobject]@{source=$key;sourcePath=$file.FullName;relative=$rel;target=$targetRel;status='conflict-preserved';reason='Canonical file differs; source copy stored for review'}) }
      continue
    }
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
    Copy-Item -LiteralPath $file.FullName -Destination $target
    $ok=(Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash -eq (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
    $records.Add([pscustomobject]@{source=$key;sourcePath=$file.FullName;relative=$rel;target=$targetRel;status=($(if($ok){'integrated-readback-verified'}else{'integrated-readback-mismatch'}));reason='Unique compatible path'})
  }
}
$manifest=[pscustomobject]@{generatedAt=(Get-Date).ToString('o');canonicalRoot=$canonical;reviewRoot=$reviewRoot;policy=[pscustomobject]@{noSilentOverwrite=$true;noDeletion=$true;noProjectDescriptorMerge=$true;excludedSensitiveAndOpaque=$true};sources=$sources;summary=[pscustomobject]@{total=$records.Count;integrated=@($records|Where-Object {$_.status -eq 'integrated-readback-verified'}).Count;identical=@($records|Where-Object {$_.status -eq 'identical-existing'}).Count;conflicts=@($records|Where-Object {$_.status -like 'conflict-*'}).Count;reviewPreserved=@($records|Where-Object {$_.status -eq 'review-preserved' -or $_.status -eq 'review-recorded-only'}).Count;failures=@($records|Where-Object {$_.status -like '*mismatch*' -or $_.status -eq 'source-missing'}).Count};records=$records}
$manifest|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $manifestPath -Encoding UTF8
$check=Get-Content -Raw -Encoding UTF8 $manifestPath|ConvertFrom-Json
if($check.summary.total -ne $records.Count){throw 'Manifest read-back count mismatch'}
Write-Output "MANIFEST=$manifestPath"; Write-Output "REVIEW_ROOT=$reviewRoot"; Write-Output ("TOTAL={0} INTEGRATED={1} IDENTICAL={2} CONFLICTS={3} REVIEW={4} FAILURES={5}" -f $check.summary.total,$check.summary.integrated,$check.summary.identical,$check.summary.conflicts,$check.summary.reviewPreserved,$check.summary.failures)
