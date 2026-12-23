tr() {
  case "${1:-}" in
    -h|--help)
      _help_render "tr" \
        "Выводит дерево каталогов через tree (оставляя -a и -C; при глубине >= 2 скрывает .git и node_modules)." \
        "tr [-h|--help] [глубина] [каталог]" \
        "  глубина     Целое число уровней (по умолчанию: 1)
  каталог     Целевой путь (по умолчанию: .)
  -h, --help  Показать эту справку" \
        "  tr
  tr 2
  tr 3 ~/proj/app"
      return 0
      ;;
  esac

  local depth="${1:-1}"
  local base_dir="${2:-.}"

  if [ "$depth" -ge 2 ] 2>/dev/null; then
    tree -C -a -L "$depth" -I '.git|node_modules' "$base_dir"
  else
    tree -C -a -L "$depth" "$base_dir"
  fi
}

p() {
  case "${1:-}" in
    -h|--help)
      _help_render "p" \
        "Переходит в каталог внутри \$HOME (по прямому имени или поиску по подстроке до глубины 3) и открывает дерево или nvim." \
        "p [-h|--help] [имя_или_запрос] [n]" \
        "  имя_или_запрос  Подкаталог в \$HOME или часть имени (если не указан — переход в \$HOME)
  n               Если передан вторым аргументом 'n', запускает nvim в целевой папке
  -h, --help      Показать эту справку" \
        "  p
  p proj
  p greek n"
      return 0
      ;;
  esac

  local base_dir="$HOME"
  local target=""

  show_tree() {
    if command -v tree >/dev/null 2>&1; then
      tree -C -a -L 2 -I '.git|node_modules'
    else
      ls -la
    fi
  }

  if [ -z "$1" ]; then
    cd -- "$base_dir" && show_tree || return 1
    return 0
  fi

  if [ -d "$base_dir/$1" ]; then
    target="$base_dir/$1"
  else
    target=$(find "$base_dir" -maxdepth 3 -type d -iname "*$1*" 2>/dev/null | head -n 1)
  fi

  if [ -z "$target" ]; then
    echo "Папка по запросу '$1' не найдена в $base_dir"
    return 1
  fi

  cd -- "$target" || return 1

  if [ "$2" = "n" ]; then
    nvim
  else
    show_tree
  fi
}

mkcd() {
  case "${1:-}" in
    -h|--help)
      _help_render "mkcd" \
        "Создаёт каталог (включая родительские) и переходит в него." \
        "mkcd [-h|--help] <каталог>" \
        "  каталог     Путь к создаваемому каталогу
  -h, --help  Показать эту справку" \
        "  mkcd .issue/drafts"
      return 0
      ;;
  esac

  if [ -z "${1:-}" ]; then
    echo "Ошибка: укажи имя каталога. Используй: mkcd --help" >&2
    return 1
  fi

  mkdir -p "$1" && cd "$1"
}

rgfromto() {
  case "${1:-}" in
    -h|--help)
      _help_render "rgfromto" \
        "Находит первое совпадение шаблона через ripgrep и выводит строки от него до числа строк или до строки по regex." \
        "rgfromto [-h|--help] <шаблон> [кол_во_строк|regex_остановки] [путь...]" \
        "  шаблон              Регулярное выражение для поиска начала фрагмента через rg
  кол_во_строк|regex  Число строк с начала совпадения либо regex конца (если не задано — до конца файла)
  путь...             Файлы или каталоги для поиска
  -h, --help          Показать эту справку" \
        "  rgfromto 'iupdate()' 30 .config/shell/
  rgfromto '## Comments' '^## ' issue-42.md"
      return 0
      ;;
  esac

  local pattern="$1"
  local stop_target="${2-}"
  if [ "$#" -ge 2 ]; then
    shift 2
  elif [ "$#" -eq 1 ]; then
    shift 1
  fi

  if [ -z "$pattern" ]; then
    echo "Usage: rgfromto <pattern> [line_count|end_regex] [file_or_dir...]" >&2
    return 1
  fi

  local hit file line
  hit=$(rg -n --no-heading "$pattern" "$@" | head -n 1)
  [ -z "$hit" ] && return 1

  file="${hit%%:*}"
  line="${hit#*:}"
  line="${line%%:*}"

  if [ -z "$stop_target" ]; then
    awk -v s="$line" 'NR >= s' "$file"
  elif printf '%s' "$stop_target" | grep -Eq '^[0-9]+$'; then
    awk -v s="$line" -v n="$stop_target" 'NR >= s && NR < (s + n)' "$file"
  else
    awk -v s="$line" -v stop="$stop_target" '
      NR >= s {
        print
        c++
        if (c > 1 && $0 ~ stop) exit
      }
    ' "$file"
  fi
}

cpclip() {
  case "${1:-}" in
    -h|--help)
      _help_render "cpclip" \
        "Копирует переданные файлы (через bat без пагинации) или поток stdin в буфер обмена Termux." \
        "cpclip [-h|--help] [файл...]" \
        "  файл...     Один или несколько файлов (если не переданы — читает stdin)
  -h, --help  Показать эту справку" \
        "  cpclip notes.md
  printf 'hello' | cpclip"
      return 0
      ;;
  esac

  if [ "$#" -gt 0 ]; then
    bat -p --paging=never "$@" | termux-clipboard-set
  else
    termux-clipboard-set
  fi
}

cpf() {
  case "${1:-}" in
    -h|--help)
      _help_render "cpf" \
        "Копирует содержимое указанного файла напрямую в буфер обмена Termux." \
        "cpf [-h|--help] <файл>" \
        "  файл        Путь к существующему файлу
  -h, --help  Показать эту справку" \
        "  cpf .issue/issue-12.md"
      return 0
      ;;
  esac

  if [ "$#" -eq 0 ] || [ ! -f "$1" ]; then
    echo "Usage: cpf <file>" >&2
    return 1
  fi
  termux-clipboard-set < "$1" && echo "Copied: $1"
}

