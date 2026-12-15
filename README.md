<div align="center">

<img src="assets/banner.png" alt="opencode-bridge Banner" width="100%" />

<br/><br/>

# opencode-bridge

[![CI](https://github.com/atahansocial/opencode-bridge/actions/workflows/ci.yml/badge.svg)](https://github.com/atahansocial/opencode-bridge/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Compatible](https://img.shields.io/badge/Works%20With-Antigravity%20%C2%B7%20Claude%20Code%20%C2%B7%20Gemini%20CLI%20%C2%B7%20Codex-0f766e.svg)](#installation)

**An open-source Agent Skill (`SKILL.md`) and portable CLI wrapper that bridges Antigravity, Claude Code, Gemini CLI, Codex, and Cursor to your local [OpenCode CLI](https://opencode.ai) (`opencode run`).**

[Features](#features) · [Prerequisites](#prerequisites) · [Installation](#installation) · [Usage](#usage) · [Wrapper Script](#wrapper-script)

</div>

---

## Features

- **Zero-Hardcoding Binary Discovery**
  - Automatically detects `opencode` via `$OPENCODE_BIN`, `PATH`, `~/.opencode/bin/opencode`, `/Applications/OpenCode.app/Contents/Resources/opencode-cli`, Homebrew, or `/usr/local/bin/opencode`.
- **Smart Free Model Routing & Fallback**
  - Dynamically discovers available free models via `opencode models | grep -i free` to help conserve primary agent quota on routine coding, boilerplate, tests, code review, or summarization.
  - Includes automatic retry/fallback across available free models when a provider returns rate-limit or quota errors (`--fallback`, alias `--fallback-free`).
  - Optionally tries your own preferred models first, such as an OpenCode Go plan, before free models (see [Preferred Models](#preferred-models)).
- **Accurate OpenCode v2.4+ CLI Semantics**
  - Uses current-directory execution (`cd <repo> && opencode run ...`), `--server <url>`, `--standalone`, `--worktree`, `--continue`, `--session`, `--fork`, `--format json`, and explicit `--auto` safety boundaries.
- **Safe Collaborative Handoffs**
  - Keeps `--auto` strictly opt-in for write/command delegation, prefers read-only analysis by default, and enforces `git status` / `git diff` + test verification after edits.

---

## Prerequisites

1. **OpenCode CLI** installed locally (via the OpenCode desktop app, Homebrew, npm, or official install script).
   Verify with:
   ```bash
   opencode --version
   ```
2. Any `SKILL.md`-compatible coding agent (Antigravity, Gemini CLI, Claude Code, OpenAI Codex CLI, Cursor, etc.).

---

## Installation

### Antigravity / Gemini CLI
```bash
# Global skill (available across all workspaces via /opencode-bridge)
git clone https://github.com/atahansocial/opencode-bridge.git ~/.gemini/config/skills/opencode-bridge

# Or workspace-local skill
git clone https://github.com/atahansocial/opencode-bridge.git <your-repo>/.agents/skills/opencode-bridge
```

### Claude Code
```bash
git clone https://github.com/atahansocial/opencode-bridge.git ~/.claude/skills/opencode-bridge
```

### Codex / Cursor
```bash
# Codex / universal .agents convention
git clone https://github.com/atahansocial/opencode-bridge.git ~/.agents/skills/opencode-bridge

# Cursor project-level
git clone https://github.com/atahansocial/opencode-bridge.git <your-repo>/.cursor/skills/opencode-bridge
```

After cloning, ensure the wrapper script is executable (Git preserves executable bits, or run):
```bash
chmod +x ~/.gemini/config/skills/opencode-bridge/scripts/opencode-bridge.sh
```

---

## Usage

Once installed, invoke `/opencode-bridge` in Antigravity or ask your primary agent naturally:

- *"Use `/opencode-bridge` with a free model to generate unit tests for `src/parser.ts`."*
- *"Delegate a read-only security & edge-case review of `api/` to OpenCode."*
- *"Attach to my running `opencode serve` on `localhost:4096` and refactor `utils.py`."*
- *"Continue the last OpenCode session in this repo and fix the remaining lint errors."*

---

## Wrapper Script

`scripts/opencode-bridge.sh` is an optional portable helper for shells and agent tool calls:

```bash
# Check resolved OpenCode binary and version
./scripts/opencode-bridge.sh --check

# List currently available free models
./scripts/opencode-bridge.sh --free-models

# Run a read-only review inside a target repo
./scripts/opencode-bridge.sh --dir /path/to/repo "Review src/auth.ts for edge cases"

# Run with automatic fallback across available free models
./scripts/opencode-bridge.sh --dir /path/to/repo --fallback-free "Write Jest tests for src/math.ts"

# Allow autonomous edits in an isolated git worktree
./scripts/opencode-bridge.sh --dir /path/to/repo --worktree --auto "Refactor logger.ts"
```

### Preferred Models

If you have a paid plan such as OpenCode Go, list its models in `~/.config/opencode-bridge/models` (one per line, `#` for comments). `--fallback` tries them in order before any free model:

```text
# ~/.config/opencode-bridge/models
opencode-go/deepseek-v4.1-flash-fast
opencode-go/deepseek-v4.1-flash
```

You can also set `OPENCODE_BRIDGE_MODELS="opencode-go/deepseek-v4.1-flash-fast,opencode-go/deepseek-v4.1-flash"`, which overrides the file. Models that `opencode models` does not list are skipped with a warning. Check the chain with:

```bash
./scripts/opencode-bridge.sh --models
```

---

## Repository Structure

```text
opencode-bridge/
├── SKILL.md                     # Agent skill instructions & OpenCode CLI workflow
├── README.md                    # Documentation & cross-agent installation guide
├── CONTRIBUTING.md              # Contribution guidelines & local verification steps
├── LICENSE                      # MIT License
├── assets/
│   └── banner.png               # 2:1 comparison banner for README & social previews
├── .github/workflows/ci.yml     # Shell syntax & SKILL.md frontmatter checks
└── scripts/
    └── opencode-bridge.sh       # Portable OpenCode CLI wrapper & free-model fallback
```

---

## Contributing

Contributions are welcome! See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines and local checks.

## License

[MIT](LICENSE)
