_help_render() {
  # Использование: _help_render "<команда>" "<описание>" "<использование>" "<аргументы_и_флаги>" "<примеры>"
  local cmd="$1"
  local desc="$2"
  local usage="$3"
  local opts="$4"
  local examples="$5"

  printf '%s — %s\n\n' "$cmd" "$desc"
  printf 'Использование:\n  %s\n\n' "$usage"
  if [[ -n "$opts" ]]; then
    printf 'Аргументы и флаги:\n%s\n\n' "$opts"
  fi
  if [[ -n "$examples" ]]; then
    printf 'Примеры:\n%s\n' "$examples"
  fi
}

