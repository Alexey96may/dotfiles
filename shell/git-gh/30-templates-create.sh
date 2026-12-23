#!/usr/bin/env bash

ghtpl() {
  local include_all=0
  local do_commit=0
  local arg

  for arg in "$@"; do
    case "$arg" in
      -h|--help)
        _help_render "ghtpl" \
          "Копирует шаблоны Issue и PR из каталога шаблонов в .github/ текущего Git-репозитория." \
          "ghtpl [-h|--help] [--all] [--commit]" \
          "  --all       Дополнительно копирует расширенные шаблоны (например, design_improvement.yml, localization.yml)
  --commit    Добавляет .github/ в индекс и создаёт коммит при наличии изменений
  -h, --help  Показать эту справку" \
          "  ghtpl
  ghtpl --all --commit"
        return 0
        ;;
      --all)
        include_all=1
        ;;
      --commit)
        do_commit=1
        ;;
      *)
        echo "Ошибка: неизвестный аргумент '$arg'. Доступны: --all, --commit, --help." >&2
        return 1
        ;;
    esac
  done

  local src_dir="${GH_TEMPLATES_DIR:-$HOME/proj/.config/gh-templates}"
  local issue_tpl_dir="$src_dir/ISSUE_TEMPLATE"
  local pr_tpl_file="$src_dir/PULL_REQUEST_TEMPLATE/pull_request_template.md"

  if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "Ошибка: текущая директория не внутри Git-репозитория." >&2
    return 1
  fi

  local repo_root
  repo_root="$(git rev-parse --show-toplevel)"

  if [[ ! -d "$issue_tpl_dir" ]]; then
    echo "Ошибка: не найдена папка $issue_tpl_dir" >&2
    return 1
  fi

  if [[ ! -f "$pr_tpl_file" ]]; then
    echo "Ошибка: не найден файл $pr_tpl_file" >&2
    return 1
  fi

  mkdir -p "$repo_root/.github/ISSUE_TEMPLATE" "$repo_root/.github/PULL_REQUEST_TEMPLATE"

  [[ -f "$issue_tpl_dir/config.yml" ]] && cp -f "$issue_tpl_dir/config.yml" "$repo_root/.github/ISSUE_TEMPLATE/"

  local base_files=(
    "bug_report.yml"
    "feature_request.yml"
    "task.yml"
  )
  local f
  for f in "${base_files[@]}"; do
    if [[ -f "$issue_tpl_dir/$f" ]]; then
      cp -f "$issue_tpl_dir/$f" "$repo_root/.github/ISSUE_TEMPLATE/"
    else
      echo "Предупреждение: не найден базовый шаблон $issue_tpl_dir/$f" >&2
    fi
  done

  if (( include_all == 1 )); then
    local extra_files=(
      "design_improvement.yml"
      "localization.yml"
    )
    for f in "${extra_files[@]}"; do
      if [[ -f "$issue_tpl_dir/$f" ]]; then
        cp -f "$issue_tpl_dir/$f" "$repo_root/.github/ISSUE_TEMPLATE/"
      else
        echo "Предупреждение: не найден доп. шаблон $issue_tpl_dir/$f" >&2
      fi
    done
  fi

  cp -f "$pr_tpl_file" "$repo_root/.github/PULL_REQUEST_TEMPLATE/"

  echo "Шаблоны добавлены в $repo_root/.github/ (all=$include_all)"

  if (( do_commit == 1 )); then
    local commit_msg="chore: add base GitHub issue and PR templates"
    if (( include_all == 1 )); then
      commit_msg="chore: add extended GitHub issue and PR templates"
    fi

    git -C "$repo_root" add -- .github/
    if git -C "$repo_root" diff --cached --quiet -- .github/; then
      echo "Изменений в .github/ нет — коммит не требуется."
    else
      git -C "$repo_root" commit -m "$commit_msg"
    fi
  fi

  git -C "$repo_root" status --short .github/
}

ghissue() {
  local tpl_arg=""
  local title_arg=""
  local type_arg=""
  local labels_arg=()
  local title_from_first_line=1

  while [[ $# -gt 0 ]]; do
    case "$1" in
      -h|--help)
        _help_render "ghissue" \
          "Открывает выбранный Markdown-шаблон issue в редакторе и создаёт issue в GitHub через gh CLI." \
          "ghissue [-h|--help] [шаблон] [-t|--title заголовок] [-l|--label метка]... [--type тип] [--no-first-line-title]" \
          "  шаблон                Имя или префикс .md-шаблона (если не указан — интерактивный выбор)
  -t, --title <текст>   Заголовок issue (отключает чтение заголовка из первой строки)
  -l, --label <имя>     Метка issue (флаг можно указать несколько раз)
  --type <тип>          Тип issue для gh issue create
  --no-first-line-title Не брать заголовок issue из первой строки черновика
  -h, --help            Показать эту справку" \
          "  ghissue
  ghissue bug -t 'Crash on startup' -l bug
  ghissue task --no-first-line-title -t 'Refactor parser'"
        return 0
        ;;
      -t|--title)
        if [[ -z "${2:-}" ]]; then
          echo "Ошибка: флаг $1 требует значение." >&2
          return 1
        fi
        title_arg="$2"
        title_from_first_line=0
        shift 2
        ;;
      -l|--label)
        if [[ -z "${2:-}" ]]; then
          echo "Ошибка: флаг $1 требует значение." >&2
          return 1
        fi
        labels_arg+=("$2")
        shift 2
        ;;
      --type)
        if [[ -z "${2:-}" ]]; then
          echo "Ошибка: флаг $1 требует значение." >&2
          return 1
        fi
        type_arg="$2"
        shift 2
        ;;
      --no-first-line-title)
        title_from_first_line=0
        shift
        ;;
      -*)
        echo "Ошибка: неизвестный флаг '$1'. Доступны: -t/--title, -l/--label, --type, --no-first-line-title, -h/--help." >&2
        return 1
        ;;
      *)
        if [[ -z "$tpl_arg" ]]; then
          tpl_arg="$1"
        else
          echo "Ошибка: лишний позиционный аргумент '$1'." >&2
          return 1
        fi
        shift
        ;;
    esac
  done

  if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "Ошибка: текущая директория не внутри Git-репозитория." >&2
    return 1
  fi

  if ! command -v gh >/dev/null 2>&1; then
    echo "Ошибка: не найден 'gh' (GitHub CLI)." >&2
    return 1
  fi

  local editor_cmd="${EDITOR:-nvim}"
  local cli_dir="${GH_CLI_TEMPLATES_DIR:-$HOME/proj/.config/gh-templates/cli}"

  if [[ ! -d "$cli_dir" ]]; then
    echo "Ошибка: не найдена директория шаблонов $cli_dir" >&2
    return 1
  fi

  local available=()
  local f
  for f in "$cli_dir"/*.md; do
    [[ -f "$f" ]] && available+=("$(basename "$f")")
  done

  if (( ${#available[@]} == 0 )); then
    echo "Ошибка: в $cli_dir нет ни одного .md-шаблона." >&2
    return 1
  fi

  local chosen_file=""

  if [[ -n "$tpl_arg" ]]; then
    local candidate="$tpl_arg"
    [[ "$candidate" != *.md ]] && candidate="${candidate}.md"

    for f in "${available[@]}"; do
      if [[ "$f" == "$candidate" || "${f%.md}" == "${tpl_arg%.md}" || "$f" == "${tpl_arg}_"*".md" ]]; then
        chosen_file="$f"
        break
      fi
    done

    if [[ -z "$chosen_file" ]]; then
      echo "Ошибка: шаблон '$tpl_arg' не найден." >&2
      printf 'Доступные шаблоны: %s\n' "${available[*]}" >&2
      return 1
    fi
  else
    echo "Выберите шаблон issue:"
    local idx=1
    for f in "${available[@]}"; do
      printf '  %d) %s\n' "$idx" "$f"
      ((idx++))
    done

    local reply
    read -r -p "Номер или имя: " reply
    if [[ "$reply" =~ ^[0-9]+$ ]] && (( reply >= 1 && reply <= ${#available[@]} )); then
      chosen_file="${available[$((reply - 1))]}"
    else
      local norm="${reply%.md}"
      for f in "${available[@]}"; do
        if [[ "$f" == "$reply" || "${f%.md}" == "$norm" ]]; then
          chosen_file="$f"
          break
        fi
      done
    fi

    if [[ -z "$chosen_file" ]]; then
      echo "Отменено или некорректный выбор." >&2
      return 1
    fi
  fi

  local src_path="$cli_dir/$chosen_file"
  local tmp_dir="${TMPDIR:-/tmp}"
  local tmp_file
  tmp_file="$(mktemp "$tmp_dir/gh-issue-XXXXXX.md")" || {
    echo "Ошибка: не удалось создать временный файл." >&2
    return 1
  }

  trap 'rm -f -- "$tmp_file"' RETURN INT TERM

  if (( title_from_first_line == 1 )) && [[ -z "$title_arg" ]]; then
    {
      printf '<!-- Write issue title on line 1 (e.g. "# Fix save bug"), or leave empty -->\n\n'
      cat -- "$src_path"
    } > "$tmp_file"
  else
    cp -f -- "$src_path" "$tmp_file"
  fi

  if ! "$editor_cmd" "$tmp_file"; then
    echo "Ошибка: редактор завершился с ненулевым кодом." >&2
    return 1
  fi

  if (( title_from_first_line == 1 )) && [[ -z "$title_arg" ]]; then
    local first_line=""
    IFS= read -r first_line < "$tmp_file" || true

    if [[ -n "$first_line" && "$first_line" != \<!--* ]]; then
      first_line="${first_line#\# }"
      first_line="${first_line#\#\# }"
      title_arg="$first_line"

      local body_only
      body_only="$(mktemp "$tmp_dir/gh-body-XXXXXX.md")" || return 1
      tail -n +2 -- "$tmp_file" | sed '1{/^$/d;}' > "$body_only"
      mv -f -- "$body_only" "$tmp_file"
    else
      local body_only
      body_only="$(mktemp "$tmp_dir/gh-body-XXXXXX.md")" || return 1
      tail -n +2 -- "$tmp_file" | sed '1{/^$/d;}' > "$body_only"
      mv -f -- "$body_only" "$tmp_file"
    fi
  fi

  if [[ ! -s "$tmp_file" && -z "$title_arg" ]]; then
    echo "Черновик пуст — создание issue отменено."
    return 1
  fi

  local answer
  read -r -p "Создать issue в GitHub из '$chosen_file'? [y/N]: " answer
  case "$answer" in
    [yY]|[yY][eE][sS])
      local cmd=(gh issue create --body-file "$tmp_file")
      [[ -n "$title_arg" ]] && cmd+=(--title "$title_arg")
      [[ -n "$type_arg" ]] && cmd+=(--type "$type_arg")
      local lbl
      for lbl in "${labels_arg[@]}"; do
        cmd+=(--label "$lbl")
      done
      "${cmd[@]}"
      ;;
    *)
      echo "Отправка отменена. Временный файл будет удалён."
      return 1
      ;;
  esac
}

