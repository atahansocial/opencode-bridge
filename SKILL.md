---
name: opencode-bridge
description: Delegate coding, analysis, refactoring, or review tasks to the local OpenCode CLI (`opencode run`) and integrate results back into your primary AI coding agent. Activate whenever the user asks to run a task with OpenCode, delegate work to OpenCode, conserve primary agent quota with OpenCode free models, or connect to a running OpenCode server.
---

# OpenCode CLI Integration (`opencode-bridge`)

Use this skill whenever the user asks to run, delegate, or cross-check a task using a local **OpenCode CLI** installation, or asks to conserve primary agent quota by offloading work to OpenCode free models.

---

## 0. Binary Discovery

Resolve the `opencode` binary dynamically without hardcoding user-specific paths. You can either use the bundled helper `scripts/opencode-bridge.sh` (located relative to this skill) or resolve it inline:

```bash
OPENCODE="${OPENCODE_BIN:-$(command -v opencode || true)}"
if [ -z "$OPENCODE" ]; then
  for candidate in \
    "$HOME/.opencode/bin/opencode" \
    "/Applications/OpenCode.app/Contents/Resources/opencode-cli" \
    "/opt/homebrew/bin/opencode" \
    "/usr/local/bin/opencode"; do
    if [ -x "$candidate" ]; then
      OPENCODE="$candidate"
      break
    fi
  done
fi
[ -n "$OPENCODE" ] || { echo "OpenCode CLI not found. Install OpenCode or set OPENCODE_BIN." >&2; exit 1; }
```

---

## 1. Smart Routing & Free Model Fallback

- **Checking available models:** Run `"$OPENCODE" models` (or `"$OPENCODE" models | grep -i free`) to discover currently active free models before picking one. Model availability changes across OpenCode releases, so always check dynamically rather than assuming a static list.
- **When to use OpenCode free models:**
  - When the user asks to save primary agent quota, use a free model, or offload routine/bulk coding, boilerplate, test generation, refactoring, code review, or summarization.
  - Typical free models (verify first via `opencode models | grep -i free`):
    1. `opencode/deepseek-v4.1-flash-free` (fast coding & general tasks)
    2. `opencode/mimo-v2.6-flash-free`
    3. `opencode/hy4-flash-free`
    4. `opencode/nemotron-3.5-lightning-free`
- **Preferred (paid plan) models first:** The user may list models from a paid plan such as OpenCode Go in `${XDG_CONFIG_HOME:-~/.config}/opencode-bridge/models` (one per line) or in `$OPENCODE_BRIDGE_MODELS` (comma or space separated). When either is set, use those models first, in the listed order, and fall back to free models only after they fail. Run `scripts/opencode-bridge.sh --models` to see the resulting chain.
- **Automatic Fallback:** If a selected model returns a rate-limit, quota, capacity, or provider error, automatically retry with the next model in the chain: preferred models, then free models from `"$OPENCODE" models | grep -i free`. `scripts/opencode-bridge.sh --fallback` does this for you (`--fallback-free` is an alias).
- **Quota Note:** Most host agents cannot programmatically read their own remaining quota percentage, so quota-based switching happens when requested by the user or when offloading heavy/repetitive subtasks proactively.

---

## 2. Non-Interactive Task Delegation (`opencode run`)

Change into the target repository directory before invoking `opencode run` (OpenCode v2.4+ operates on the current working directory; do not pass deprecated flags like `--dir` or `--attach` to `opencode run`):

```bash
# Basic task in a specific project directory
(cd "/path/to/project" && "$OPENCODE" run "<clear, actionable prompt>")

# Attach specific files as context
(cd "/path/to/project" && "$OPENCODE" run -f src/main.ts "<prompt>")

# Use a specific provider/model
(cd "/path/to/project" && "$OPENCODE" run -m "<provider/model>" "<prompt>")

# Continue the most recent OpenCode session in that project
(cd "/path/to/project" && "$OPENCODE" run --continue "<follow-up prompt>")

# Resume a specific session ID (use --fork to branch without mutating the original)
(cd "/path/to/project" && "$OPENCODE" run --session "<session-id>" "<follow-up prompt>")

# Run in an isolated git worktree
(cd "/path/to/project" && "$OPENCODE" run --worktree "<prompt>")

# Allow OpenCode to auto-approve permissions (only when edits/commands are requested)
(cd "/path/to/project" && "$OPENCODE" run --auto "<prompt>")

# Keep automated/scripted runs out of the interactive session list
(cd "/path/to/project" && "$OPENCODE" run --archived --format json "<prompt>")
```

### Important Notes on Flags
- Always run from inside the target project directory (`cd "/path/to/project" && ...`) so OpenCode resolves the right repo context and session history.
- Only pass `--auto` when the user explicitly asks OpenCode to edit files or run commands autonomously; for read-only analysis, code review, or planning, omit `--auto` (or explicitly instruct OpenCode to perform read-only inspection).
- Consider `--worktree` (or `-w <name>`) when delegating risky or parallel edits so changes stay isolated in a git worktree.
- Use `--format json` if structured event parsing is needed; otherwise default output is best.
- For long-running OpenCode tasks, run asynchronously / in the background and wait for completion rather than polling in a tight loop.

---

## 3. Connecting to a Running OpenCode Server (`opencode serve` / `service`)

By default, `opencode run` uses the OpenCode background service if configured, or you can target an explicit server URL or private instance:

```bash
# Connect to a specific running `opencode serve` URL (e.g. http://localhost:4096)
(cd "/path/to/project" && "$OPENCODE" run --server http://localhost:4096 "<prompt>")

# Force a private standalone server instead of the background service
(cd "/path/to/project" && "$OPENCODE" run --standalone "<prompt>")

# Check background service status
"$OPENCODE" service status
```

Check if a local OpenCode server is listening before passing `--server` (e.g. `lsof -i :4096` or `pgrep -f "opencode serve"`).

---

## 4. Collaborative Workflow Best Practices

1. **Clear Handoff:** Give OpenCode a focused, concrete prompt with exact file paths, constraints, and expected output.
2. **Verify Results:** After OpenCode completes edits in a repository, inspect `git status` / `git diff` and run relevant builds or tests to verify correctness before reporting back to the user.
3. **Avoid Conflicting Concurrent Edits:** Do not edit the same files simultaneously while an OpenCode background task is actively modifying them (unless using separate `--worktree` branches).
