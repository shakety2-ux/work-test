#!/usr/bin/env bash
# 이 저장소의 에이전트·팀장 스킬·조직도를 ~/.claude 전역에 설치한다.
set -e
src="$(cd "$(dirname "$0")" && pwd)"; dst="$HOME/.claude"
mkdir -p "$dst/agents" "$dst/skills"
cp "$src"/.claude/agents/*.md "$dst/agents/"
cp -r "$src"/.claude/skills/* "$dst/skills/"
if grep -q "<!-- agent-team -->" "$dst/CLAUDE.md" 2>/dev/null; then echo "조직도 이미 있음"; else printf '\n' >> "$dst/CLAUDE.md"; cat "$src/CLAUDE.md" >> "$dst/CLAUDE.md"; echo "조직도 추가"; fi
echo "설치 완료"
