$root = 'C:\Ash\agents'
$outPath = 'C:\Users\NewUser\Documents\NOMADZ-0\nmdz-agent-reconciliation.md'
$ids = @{
  'ash' = 'MID-80783749U1796701-B49471-1674-2EAA16'
  'spark' = 'MID-90783749U1796704-B49471-4686-4BE250'
  'nora' = 'MID-17783749U1796705-B49471-1869-FC3104'
  'fritz' = 'MID-73783749U1796705-B49471-4814-58805A'
  'xurator' = 'MID-64783749U1796705-B49471-3075-86B3AC'
  'merlin' = 'MID-71783749U1796705-B49471-3813-B6A920'
  'slyme' = 'MID-81783749U1796705-B49471-3305-93C050'
}
$rows = @()
foreach ($dir in Get-ChildItem -LiteralPath $root -Directory | Sort-Object Name) {
  $agentPath = Join-Path $dir.FullName 'agent.md'
  if (-not (Test-Path -LiteralPath $agentPath -PathType Leaf)) { continue }
  $raw = Get-Content -LiteralPath $agentPath -Raw -Encoding UTF8
  $head = [regex]::Match($raw, '(?m)^##\s+(.+?)\s*$').Groups[1].Value.Trim()
  $name = ($head -replace '^\d+\.\s*','') -replace '\s+—.*$',''
  $name = $name.Trim()
  if ($dir.Name -eq 'sol') {
    $status = 'Skipped by default'
    $evidence = '§26 SOL; no creation or import permitted without direct in-app authorization from Brett.'
    $id = '—'
  } elseif ($ids.ContainsKey($dir.Name)) {
    $status = 'Confirmed saved / current NOMADZ roster'
    $evidence = "Current roster confirms this member in NOMADZ; exact Agent Hub ID: $($ids[$dir.Name]); group membership is confirmed by the current team roster."
    $id = $ids[$dir.Name]
  } else {
    $status = 'Source present; Agent Hub import unconfirmed'
    $evidence = 'No matching member appears in the current roster snapshot available to this task. No import, retry, or new agent creation was attempted; Agent Hub save state is therefore unconfirmed.'
    $id = '—'
  }
  $skill = if (Test-Path -LiteralPath (Join-Path $dir.FullName 'SKILL.md') -PathType Leaf) { 'present' } else { 'missing' }
  $rows += [pscustomobject]@{ Section=$head; Folder=$dir.Name; Skill=$skill; Status=$status; ID=$id; Evidence=$evidence }
}
$rows = $rows | Sort-Object { [int](([regex]::Match($_.Section, '^\d+')).Value) }, Folder
$lines = @()
$lines += '# NOMADZ Agent Configuration Reconciliation'
$lines += ''
$lines += "Generated: $(Get-Date -Format o)"
$lines += "Source root: $root"
$lines += ''
$lines += '## Scope and safety'
$lines += ''
$lines += '- This report reconciles source folders with the current roster snapshot; it does not claim a missing Agent Hub record was deleted or definitively absent.'
$lines += '- No Agent Hub creation/import was attempted because the available evidence does not expose a safe instruction-preserving import operation with save/read-back confirmation.'
$lines += '- Existing source files and skills were preserved. No retries, deletions, public actions, or spending occurred.'
$lines += '- §26 SOL is skipped by default.'
$lines += ''
$lines += '## Summary'
$lines += ''
$lines += "- Source agent folders audited: $($rows.Count)"
$lines += "- Confirmed current NOMADZ roster mappings: $(($rows | Where-Object Status -like 'Confirmed*').Count)"
$lines += "- Source folders with unconfirmed Agent Hub import: $(($rows | Where-Object Status -like 'Source present*').Count)"
$lines += "- Skipped by default: $(($rows | Where-Object Status -eq 'Skipped by default').Count)"
$lines += '- Confirmed roster members without a matching source folder: Deep Research Expert (no source folder mapping supplied in this task).'
$lines += ''
$lines += '## Per-source mapping'
$lines += ''
$lines += '| Source section | Folder | Skill | Status | Agent Hub ID | Evidence / blocker |'
$lines += '|---|---|---|---|---|---|'
foreach ($r in $rows) {
  $safeSection = $r.Section -replace '\|','/'
  $safeEvidence = $r.Evidence -replace '\|','/'
  $lines += "| $safeSection | ``$($r.Folder)`` | $($r.Skill) | $($r.Status) | ``$($r.ID)`` | $safeEvidence |"
}
$lines += ''
$lines += '## Current confirmed IDs'
$lines += ''
$lines += '- ASH — `MID-80783749U1796701-B49471-1674-2EAA16` — current Team Lead and NOMADZ member.'
$lines += '- Spark — `MID-90783749U1796704-B49471-4686-4BE250` — current NOMADZ member.'
$lines += '- NORA — `MID-17783749U1796705-B49471-1869-FC3104` — current NOMADZ member.'
$lines += '- Fritz — `MID-73783749U1796705-B49471-4814-58805A` — current NOMADZ member.'
$lines += '- Xurator — `MID-64783749U1796705-B49471-3075-86B3AC` — current NOMADZ member.'
$lines += '- Merlin — `MID-71783749U1796705-B49471-3813-B6A920` — current NOMADZ member.'
$lines += '- SLYME — `MID-81783749U1796705-B49471-3305-93C050` — current NOMADZ member.'
$lines += ''
$lines += '## NOMADZ-0 work boundary'
$lines += ''
$lines += 'This reconciliation does not modify NOMADZ-0. The previously reported launch configuration remains separate from this roster task; runtime launch/export still require Godot availability and actual execution verification.'
[System.IO.File]::WriteAllText($outPath, ($lines -join "`r`n") + "`r`n", [System.Text.UTF8Encoding]::new($false))
$readback = [System.IO.File]::ReadAllText($outPath, [System.Text.UTF8Encoding]::new($false))
if (-not $readback.Contains('| Source section | Folder | Skill | Status | Agent Hub ID | Evidence / blocker |')) { throw 'Report read-back validation failed.' }
Write-Output $outPath
Write-Output ("rows=" + $rows.Count)
