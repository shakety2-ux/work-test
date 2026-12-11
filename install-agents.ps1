# Installs this repo's agents, lead skills and routing table into %USERPROFILE%\.claude
# Run from the repo folder:  powershell -ExecutionPolicy Bypass -File .\install-agents.ps1
$ErrorActionPreference = "Stop"
$src = $PSScriptRoot
$dst = Join-Path $env:USERPROFILE ".claude"
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
New-Item -ItemType Directory -Force -Path "$dst\agents", "$dst\skills" | Out-Null
$global = Join-Path $dst "CLAUDE.md"
if (Test-Path $global) { Copy-Item $global "$global.bak-$stamp" }
Copy-Item "$src\.claude\agents\*.md" "$dst\agents\" -Force
Copy-Item "$src\.claude\skills\*" "$dst\skills\" -Recurse -Force
$utf8 = New-Object System.Text.UTF8Encoding($false)
$block = [System.IO.File]::ReadAllText("$src\CLAUDE.md", $utf8)
$old = ""
if (Test-Path $global) { $old = [System.IO.File]::ReadAllText($global, $utf8) }
if ($old -match "<!-- agent-team -->") {
  Write-Host "Routing table already in global CLAUDE.md - skipped"
} else {
  [System.IO.File]::WriteAllText($global, $old + "`r`n" + $block, $utf8)
  Write-Host "Routing table added to global CLAUDE.md (backup: CLAUDE.md.bak-$stamp)"
}
Write-Host "Done. Restart the Claude app, open Code in Local mode and type /agents to check."
