# Contributing to opencode-bridge

Thanks for helping improve `opencode-bridge`!

## Guidelines

1. Keep `SKILL.md` portable—never commit hardcoded personal home paths (`/Users/<name>/...`).
2. Keep `scripts/opencode-bridge.sh` compatible with standard `bash` (including macOS default Bash 3.2 and modern Linux Bash 5.x).
3. Verify any documented `opencode` flags against the actual `opencode --help` / `opencode run --help` output.

## Local Checks

```bash
bash -n scripts/opencode-bridge.sh
zsh -n scripts/opencode-bridge.sh
./scripts/opencode-bridge.sh --help
./scripts/opencode-bridge.sh --check
```
