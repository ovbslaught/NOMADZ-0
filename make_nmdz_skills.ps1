$root = 'C:\Ash\agents'
$created = @()
$existing = @()
$skipped = @()
$errors = @()
$dirs = Get-ChildItem -LiteralPath $root -Directory | Sort-Object Name
foreach ($dir in $dirs) {
    $agentPath = Join-Path $dir.FullName 'agent.md'
    $skillPath = Join-Path $dir.FullName 'SKILL.md'
    if (-not (Test-Path -LiteralPath $agentPath -PathType Leaf)) { continue }
    if ($dir.Name -eq 'sol') {
        $skipped += [pscustomobject]@{ folder=$dir.Name; reason='§26 SOL skipped by default' }
        continue
    }
    if (Test-Path -LiteralPath $skillPath -PathType Leaf) {
        $existing += [pscustomobject]@{ folder=$dir.Name; path=$skillPath }
        continue
    }
    try {
        $raw = Get-Content -LiteralPath $agentPath -Raw -Encoding UTF8
        $purposeMatch = [regex]::Match($raw, '(?m)^\*\*Purpose:\*\*\s*(.+?)\s*$')
        $purpose = if ($purposeMatch.Success) { $purposeMatch.Groups[1].Value.Trim() } else { 'Card-grounded NOMADZ agent skill.' }
        $blockMatch = [regex]::Match($raw, '(?s)```\r?\n(.*?)\r?\n```')
        if (-not $blockMatch.Success) { throw "No instruction code fence found in $agentPath" }
        $block = $blockMatch.Groups[1].Value
        $skillName = (($dir.Name.ToLowerInvariant() -replace '[^a-z0-9]+','-').Trim('-')) + '-agent-skill'
        $description = "Card-grounded skill for $($dir.Name): $purpose Use this skill when work requires this agent's defined role, identity, or workflow."
        $out = "---`r`nname: $skillName`r`ndescription: >-`r`n  $description`r`n---`r`n`r`n# Card-grounded instructions`r`n`r`n$block`r`n"
        [System.IO.File]::WriteAllText($skillPath, $out, [System.Text.UTF8Encoding]::new($false))
        $readback = [System.IO.File]::ReadAllText($skillPath, [System.Text.UTF8Encoding]::new($false))
        if ($readback -ne $out) { throw "Read-back mismatch for $skillPath" }
        $created += [pscustomobject]@{ folder=$dir.Name; skill=$skillName; path=$skillPath; status='created-readback-verified' }
    } catch {
        $errors += [pscustomobject]@{ folder=$dir.Name; path=$skillPath; error=$_.Exception.Message }
    }
}
$audit = [pscustomobject]@{
    generatedAt=(Get-Date).ToString('o'); root=$root; created=$created; existing=$existing; skipped=$skipped; errors=$errors
}
$auditPath = 'C:\Users\NewUser\Documents\NOMADZ-0\nmdz-skill-audit.json'
$audit | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $auditPath -Encoding UTF8
Write-Output $auditPath
Write-Output ("created=" + $created.Count + "; existing=" + $existing.Count + "; skipped=" + $skipped.Count + "; errors=" + $errors.Count)
