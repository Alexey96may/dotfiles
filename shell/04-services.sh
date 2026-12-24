llm-up() {
  case "${1:-}" in
    -h|--help)
      _help_render "llm-up" \
        "Запускает локальный llama-server в фоне и пишет лог в \$HOME/models/llama-server.log." \
        "llm-up [-h|--help] [путь_к_модели] [порт]" \
        "  путь_к_модели  Путь к .gguf модели (по умолчанию: \$HOME/models/qwen3-1.7b-q4_k_m.gguf)
  порт           TCP-порт сервера (по умолчанию: 8080)
  -h, --help     Показать эту справку" \
        "  llm-up
  llm-up ~/models/other.gguf 8081"
      return 0
      ;;
  esac

  local model="${1:-$HOME/models/qwen3-1.7b-q4_k_m.gguf}"
  local port="${2:-8080}"
  nohup "$HOME/llama.cpp/build/bin/llama-server" \
    -m "$model" -t 4 -c 2048 -np 1 --jinja \
    --host 127.0.0.1 --port "$port" \
    >"$HOME/models/llama-server.log" 2>&1 &
  echo "llama-server запущен на http://127.0.0.1:$port (PID $!)"
}

llm-down() {
  case "${1:-}" in
    -h|--help)
      _help_render "llm-down" \
        "Останавливает запущенный процесс llama-server." \
        "llm-down [-h|--help]" \
        "  -h, --help  Показать эту справку" \
        "  llm-down"
      return 0
      ;;
  esac

  pkill -f "llama-server" 2>/dev/null && echo "llama-server остановлен" || echo "Сервер не запущен"
}

pg-lab() {
  case "${1:-}" in
    -h|--help)
      _help_render "pg-lab" \
        "При необходимости запускает PostgreSQL в Termux и открывает сессию psql в базе lab." \
        "pg-lab [-h|--help]" \
        "  -h, --help  Показать эту справку" \
        "  pg-lab"
      return 0
      ;;
  esac

  pg_ctl -D "$PREFIX/var/lib/postgresql" status >/dev/null 2>&1 || \
    pg_ctl -D "$PREFIX/var/lib/postgresql" start
  psql -d lab
}

pg-stop() {
  case "${1:-}" in
    -h|--help)
      _help_render "pg-stop" \
        "Останавливает сервер PostgreSQL в Termux." \
        "pg-stop [-h|--help]" \
        "  -h, --help  Показать эту справку" \
        "  pg-stop"
      return 0
      ;;
  esac

  pg_ctl -D "$PREFIX/var/lib/postgresql" stop
}

pg-reset() {
  case "${1:-}" in
    -h|--help)
      _help_render "pg-reset" \
        "Запускает PostgreSQL (если остановлен), разрывает активные подключения к lab, пересоздаёт базу и накатывает SQL-файл." \
        "pg-reset [-h|--help] [путь_к_sql]" \
        "  путь_к_sql  Путь к seed SQL-файлу (по умолчанию: \$HOME/algo-lab/seed.sql)
  -h, --help  Показать эту справку" \
        "  pg-reset
  pg-reset ~/algo-lab/test_data.sql"
      return 0
      ;;
  esac

  local sql_file="${1:-$HOME/algo-lab/seed.sql}"

  pg_ctl -D "$PREFIX/var/lib/postgresql" status >/dev/null 2>&1 || \
    pg_ctl -D "$PREFIX/var/lib/postgresql" start

  psql -d postgres -v ON_ERROR_STOP=1 -c \
    "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname = 'lab' AND pid <> pg_backend_pid();" \
    >/dev/null

  dropdb --if-exists lab && createdb lab

  if [ -f "$sql_file" ]; then
    psql -d lab -v ON_ERROR_STOP=1 -f "$sql_file"
  else
    echo "SQL-файл не найден: $sql_file (база lab создана пустой)"
  fi
}

mdb-lab() {
  case "${1:-}" in
    -h|--help)
      _help_render "mdb-lab" \
        "При необходимости запускает MariaDB в Termux и открывает клиент в базе lab." \
        "mdb-lab [-h|--help]" \
        "  -h, --help  Показать эту справку" \
        "  mdb-lab"
      return 0
      ;;
  esac

  if ! mariadb-admin ping --silent 2>/dev/null; then
    mariadbd-safe --datadir="$PREFIX/var/lib/mysql" >/dev/null 2>&1 &
    local i=0
    while ! mariadb-admin ping --silent 2>/dev/null; do
      i=$((i + 1))
      if [ "$i" -ge 30 ]; then
        echo "MariaDB не поднялась за отведённое время" >&2
        return 1
      fi
      sleep 0.5
    done
  fi

  mariadb -D lab
}

mdb-stop() {
  case "${1:-}" in
    -h|--help)
      _help_render "mdb-stop" \
        "Останавливает сервер MariaDB в Termux." \
        "mdb-stop [-h|--help]" \
        "  -h, --help  Показать эту справку" \
        "  mdb-stop"
      return 0
      ;;
  esac

  mariadb-admin shutdown 2>/dev/null || pkill -f "mariadbd" 2>/dev/null || echo "MariaDB не запущена"
}

mdb-reset() {
  case "${1:-}" in
    -h|--help)
      _help_render "mdb-reset" \
        "Запускает MariaDB (если остановлена), пересоздаёт базу lab и накатывает SQL-файл." \
        "mdb-reset [-h|--help] [путь_к_sql]" \
        "  путь_к_sql  Путь к seed SQL-файлу (по умолчанию: \$HOME/algo-lab/seed.sql)
  -h, --help  Показать эту справку" \
        "  mdb-reset
  mdb-reset ~/algo-lab/seed_mysql.sql"
      return 0
      ;;
  esac

  local sql_file="${1:-$HOME/algo-lab/seed.sql}"

  if ! mariadb-admin ping --silent 2>/dev/null; then
    mariadbd-safe --datadir="$PREFIX/var/lib/mysql" >/dev/null 2>&1 &
    local i=0
    while ! mariadb-admin ping --silent 2>/dev/null; do
      i=$((i + 1))
      if [ "$i" -ge 30 ]; then
        echo "MariaDB не поднялась за отведённое время" >&2
        return 1
      fi
      sleep 0.5
    done
  fi

  mariadb -e "DROP DATABASE IF EXISTS lab; CREATE DATABASE lab CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"

  if [ -f "$sql_file" ]; then
    mariadb -D lab < "$sql_file"
  else
    echo "SQL-файл не найден: $sql_file (база lab создана пустой)"
  fi
}