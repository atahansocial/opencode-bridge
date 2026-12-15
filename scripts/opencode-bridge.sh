#!/usr/bin/env bash
set -euo pipefail

# Portable wrapper for delegating tasks to the local OpenCode CLI (`opencode run`).

usage() {
  cat <<'EOF'
Usage:
  opencode-bridge.sh --check
  opencode-bridge.sh --free-models
  opencode-bridge.sh --models
  opencode-bridge.sh [--dir <path>] [--fallback|--fallback-free] [opencode run flags...] [--] <prompt>

Options:
  --check           Print the resolved OpenCode binary path and version.
  --free-models     List currently available free models from `opencode models`.
  --models          Print the fallback chain: preferred models first, then free models.
  --dir <path>      Run OpenCode inside <path> instead of the current directory.
  --fallback        Try your preferred models first (e.g. an OpenCode Go plan), then
                    available free models, moving on when one hits a rate/quota limit.
  --fallback-free   Same as --fallback (kept for compatibility).
  -h, --help        Show this help message.

Environment:
  OPENCODE_BIN               Optional explicit path to the `opencode` executable.
  OPENCODE_BRIDGE_MODELS     Optional preferred models, separated by commas or spaces,
                             tried before free models. Overrides the config file.

Config file:
  ${XDG_CONFIG_HOME:-~/.config}/opencode-bridge/models
                             One preferred model per line ('#' starts a comment).

Examples:
  opencode-bridge.sh --check
  opencode-bridge.sh --free-models
  opencode-bridge.sh --dir /path/to/repo --auto "Write unit tests for auth.ts"
  opencode-bridge.sh --dir /path/to/repo --fallback "Review src/ for edge cases"
EOF
}

resolve_opencode_bin() {
  if [ -n "${OPENCODE_BIN:-}" ]; then
    if [ -x "$OPENCODE_BIN" ]; then
      printf '%s\n' "$OPENCODE_BIN"
      return 0
    fi
    echo "Error: OPENCODE_BIN is set to '$OPENCODE_BIN' but is not executable." >&2
    return 1
  fi

  local from_path
  from_path="$(command -v opencode 2>/dev/null || true)"
  if [ -n "$from_path" ] && [ -x "$from_path" ]; then
    printf '%s\n' "$from_path"
    return 0
  fi

  local candidate
  for candidate in \
    "$HOME/.opencode/bin/opencode" \
    "/Applications/OpenCode.app/Contents/Resources/opencode-cli" \
    "/opt/homebrew/bin/opencode" \
    "/usr/local/bin/opencode"; do
    if [ -x "$candidate" ]; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done

  echo "Error: OpenCode CLI not found. Install OpenCode or set OPENCODE_BIN." >&2
  return 1
}

list_free_models() {
  local bin="$1"
  "$bin" models 2>/dev/null | grep -i "free" || true
}

list_preferred_models() {
  if [ -n "${OPENCODE_BRIDGE_MODELS:-}" ]; then
    printf '%s\n' "$OPENCODE_BRIDGE_MODELS" | tr ', ' '\n\n' | sed '/^$/d'
    return 0
  fi
  local config_file="${XDG_CONFIG_HOME:-$HOME/.config}/opencode-bridge/models"
  if [ -f "$config_file" ]; then
    sed -e 's/#.*//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' "$config_file" | sed '/^$/d'
  fi
}

# Preferred models that OpenCode reports as available, then free models, without duplicates.
list_fallback_models() {
  local bin="$1"
  local available
  available="$("$bin" models 2>/dev/null || true)"

  local model
  while IFS= read -r model; do
    [ -n "$model" ] || continue
    if printf '%s\n' "$available" | grep -qxF "$model"; then
      printf '%s\n' "$model"
    else
      echo "[opencode-bridge] Skipping preferred model not listed by 'opencode models': $model" >&2
    fi
  done < <(list_preferred_models)

  printf '%s\n' "$available" | grep -i "free" || true
}

dedupe_lines() {
  awk 'NF && !seen[$0]++'
}

is_retryable_error() {
  local log_file="$1"
  grep -qiE "rate[- ]?limit|quota|too many requests|429|capacity|overloaded|temporarily unavailable|provider error" "$log_file"
}

run_with_fallback() {
  local bin="$1"
  shift

  local models=()
  local line
  while IFS= read -r line; do
    [ -n "$line" ] && models+=("$line")
  done < <(list_fallback_models "$bin" | dedupe_lines)

  if [ "${#models[@]}" -eq 0 ]; then
    echo "Error: No preferred or free models available from '$bin models'." >&2
    return 1
  fi

  local tmp_log
  tmp_log="$(mktemp)"

  local model
  local status
  for model in "${models[@]}"; do
    echo "[opencode-bridge] Trying model: $model" >&2
    status=0
    "$bin" run -m "$model" "$@" 2>"$tmp_log" || status=$?
    if [ "$status" -eq 0 ]; then
      cat "$tmp_log" >&2
      rm -f "$tmp_log"
      return 0
    fi

    cat "$tmp_log" >&2
    if is_retryable_error "$tmp_log"; then
      echo "[opencode-bridge] Model '$model' failed with a retryable provider/quota error; trying next model..." >&2
      continue
    fi
    rm -f "$tmp_log"
    return "$status"
  done

  rm -f "$tmp_log"
  echo "Error: All models in the fallback chain failed." >&2
  return 1
}

main() {
  local mode="run"
  local target_dir=""
  local fallback="false"
  local forward_args=()

  while [ "$#" -gt 0 ]; do
    case "$1" in
      -h|--help)
        usage
        return 0
        ;;
      --check)
        mode="check"
        shift
        ;;
      --free-models)
        mode="free-models"
        shift
        ;;
      --dir)
        if [ "$#" -lt 2 ] || [ -z "$2" ]; then
          echo "Error: --dir requires a directory path." >&2
          return 1
        fi
        target_dir="$2"
        shift 2
        ;;
      --models)
        mode="models"
        shift
        ;;
      --fallback|--fallback-free)
        fallback="true"
        shift
        ;;
      --)
        shift
        while [ "$#" -gt 0 ]; do
          forward_args+=("$1")
          shift
        done
        ;;
      *)
        forward_args+=("$1")
        shift
        ;;
    esac
  done

  local bin
  bin="$(resolve_opencode_bin)"

  case "$mode" in
    check)
      echo "Binary: $bin"
      "$bin" --version
      return 0
      ;;
    free-models)
      list_free_models "$bin"
      return 0
      ;;
    models)
      list_fallback_models "$bin" | dedupe_lines
      return 0
      ;;
  esac

  if [ "${#forward_args[@]}" -eq 0 ]; then
    usage >&2
    return 1
  fi

  if [ -n "$target_dir" ]; then
    if [ ! -d "$target_dir" ]; then
      echo "Error: Target directory does not exist: $target_dir" >&2
      return 1
    fi
    cd "$target_dir"
  fi

  if [ "$fallback" = "true" ]; then
    run_with_fallback "$bin" "${forward_args[@]}"
  else
    "$bin" run "${forward_args[@]}"
  fi
}

main "$@"
