#!/usr/bin/env bash
# Install five video-analysis tools for Claude Code in one go (macOS / Linux)
#   1) Agent Reach  - search and read YouTube, X, Reddit, Xiaohongshu, etc.
#   2) yt-dlp       - download videos
#   3) watch        - turn a video into frames + transcript (Claude Code skill)
#   4) earshot      - listen to and make sound effects (CLI + skills)
#   5) OpenMontage  - make videos (cloned to ~/OpenMontage)
# Prerequisites: git, Python 3.10+, ffmpeg, Node.js 22+
set -euo pipefail

command -v uv >/dev/null || curl -LsSf https://astral.sh/uv/install.sh | sh
export PATH="$HOME/.local/bin:$PATH"

echo "==> 1) Agent Reach (official GitHub only; the PyPI package with the same name is a different project)"
uv tool install --force https://github.com/Panniantong/Agent-Reach/releases/latest/download/agent-reach.zip
agent-reach setup >/dev/null

echo "==> 2) yt-dlp"
uv tool install --force yt-dlp

echo "==> 3) watch skill"
npx -y skills add bradautomates/claude-video -g --skill watch -a claude-code -y

echo "==> 4) earshot (from GitHub; the PyPI package with the same name is a different project)"
uv tool install --force "earshot[mcp] @ git+https://github.com/Leonxlnx/earshot"
npx -y skills add Leonxlnx/earshot -g -a claude-code -y

echo "==> 5) OpenMontage"
if [ ! -d "$HOME/OpenMontage" ]; then
  git clone --depth 1 https://github.com/calesthio/OpenMontage.git "$HOME/OpenMontage"
fi
(cd "$HOME/OpenMontage" && make setup)

echo
echo "Done. Restart Claude Code to load the new skills."
agent-reach version; yt-dlp --version; earshot --version
