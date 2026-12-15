#!/usr/bin/env bash
set -euo pipefail

# Portable wrapper for delegating tasks to the local OpenCode CLI (`opencode run`).

usage() {
  cat <<'EOF'
Usage:
  opencode-bridge.sh --check
  opencode-bridge.sh --free-models
  opencode-bridge.sh [--dir <path>] [--fallback-free] [opencode run flags...] [--] <prompt>

Options:
  --check           Print the resolved OpenCode binary path and version.
  --free-models     List currently available free models from `opencode models`.
  --dir <path>      Run OpenCode inside <path> instead of the current directory.
  --fallback-free   If no -m/--model is given (or if a free model hits a rate/quota
                    limit), automatically cycle through available free models.
  -h, --help        Show this help message.

Environment:
  OPENCODE_BIN      Optional explicit path to the `opencode` executable.

Examples:
  opencode-bridge.sh --check
  opencode-bridge.sh --free-models
  opencode-bridge.sh --dir /path/to/repo --auto "Write unit tests for auth.ts"
  opencode-bridge.sh --dir /path/to/repo --fallback-free "Review src/ for edge cases"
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

is_retryable_error() {
  local log_file="$1"
  grep -qiE "rate[- ]?limit|quota|too many requests|429|capacity|overloaded|temporarily unavailable|provider error" "$log_file"
}

run_with_free_fallback() {
  local bin="$1"
  shift

  local models=()
  local line
  while IFS= read -r line; do
    [ -n "$line" ] && models+=("$line")
  done < <(list_free_models "$bin")

  if [ "${#models[@]}" -eq 0 ]; then
    echo "Error: No free models returned by '$bin models'." >&2
    return 1
  fi

  local tmp_log
  tmp_log="$(mktemp)"

  local model
  local status
  for model in "${models[@]}"; do
    echo "[opencode-bridge] Trying free model: $model" >&2
    status=0
    "$bin" run -m "$model" "$@" 2>"$tmp_log" || status=$?
    if [ "$status" -eq 0 ]; then
      cat "$tmp_log" >&2
      rm -f "$tmp_log"
      return 0
    fi

    cat "$tmp_log" >&2
    if is_retryable_error "$tmp_log"; then
      echo "[opencode-bridge] Model '$model' failed with a retryable provider/quota error; trying next free model..." >&2
      continue
    fi
    rm -f "$tmp_log"
    return "$status"
  done

  rm -f "$tmp_log"
  echo "Error: All free models failed." >&2
  return 1
}

main() {
  local mode="run"
  local target_dir=""
  local fallback_free="false"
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
      --fallback-free)
        fallback_free="true"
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

  if [ "$fallback_free" = "true" ]; then
    run_with_free_fallback "$bin" "${forward_args[@]}"
  else
    "$bin" run "${forward_args[@]}"
  fi
}

main "$@"
