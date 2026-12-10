# 이 저장소의 에이전트·팀장 스킬·조직도를 내 PC 전역(%USERPROFILE%\.claude)에 설치한다.
# 실행: 저장소 폴더에서  powershell -ExecutionPolicy Bypass -File .\install-agents.ps1
$src = $PSScriptRoot
$dst = Join-Path $env:USERPROFILE ".claude"
New-Item -ItemType Directory -Force -Path "$dst\agents", "$dst\skills" | Out-Null
Copy-Item "$src\.claude\agents\*.md" "$dst\agents\" -Force
Copy-Item "$src\.claude\skills\*" "$dst\skills\" -Recurse -Force
$global = Join-Path $dst "CLAUDE.md"
$block = Get-Content "$src\CLAUDE.md" -Raw -Encoding UTF8
if ((Test-Path $global) -and ((Get-Content $global -Raw -Encoding UTF8) -match "에이전트 조직도")) {
  Write-Host "전역 CLAUDE.md에 조직도가 이미 있어 건너뜀"
} else {
  Add-Content -Path $global -Value "`n$block" -Encoding UTF8
  Write-Host "전역 CLAUDE.md에 조직도 추가"
}
Write-Host "설치 완료. Claude Code를 새로 열고 /agents 로 확인하세요."
