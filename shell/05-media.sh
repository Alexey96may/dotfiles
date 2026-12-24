#!/usr/bin/env bash
# 05-media.sh — загрузка YouTube (yt-dlp + node + ejs:github) и работа с видео/субтитрами (ffmpeg).

_media_dir="${YT_DIR:-$HOME/storage/downloads/yt}"
_media_thumb="${YT_THUMB:-1}"
_media_log_file="${YT_LOG_FILE:-}"
_media_sleep_subs="${YT_SLEEP_SUBS:-5}"
_media_sleep_reqs="${YT_SLEEP_REQS:-1}"

_yt_video_tpl="%(uploader,channel)s/%(title)s [%(id)s].%(ext)s"
_yt_pl_tpl="%(uploader,channel)s/%(playlist_title)s/%(playlist_index)02d - %(title)s [%(height)sp].%(ext)s"

_media_log() {
  local line="[$(date '+%H:%M:%S')] $*"
  printf '%s\n' "$line" >&2
  if [ -n "$_media_log_file" ]; then
    mkdir -p "$(dirname "$_media_log_file")"
    printf '%s\n' "$line" >> "$_media_log_file"
  fi
}

_yt_run() {
  yt-dlp \
    --js-runtimes node \
    --remote-components ejs:github \
    --socket-timeout 15 \
    --retries 5 \
    --sleep-requests "$_media_sleep_reqs" \
    --newline \
    --print after_move:filepath \
    -P "$_media_dir" \
    "$@"
}

_yt_norm_langs() {
  local raw="${1:-es,ru}"
  local out="" item code
  IFS=',' read -r -a parts <<< "$raw"
  for item in "${parts[@]}"; do
    code="$(echo "$item" | tr -d '[:space:]')"
    [ -z "$code" ] && continue
    case "$code" in
      sp) code="es" ;;
      gr) code="el" ;;
      ua) code="uk" ;;
    esac
    case ",${out}," in
      *,"${code}",*) ;;
      *) out="${out:+${out},}${code}" ;;
    esac
  done
  printf '%s' "${out:-es,ru}"
}

_yt_find_by_id() {
  local vid_id="$1"
  local suffix="$2"
  [ -z "$vid_id" ] && return 0
  find "$_media_dir" -type f -name "*${suffix}" | grep -F "[${vid_id}]" | head -n 1
}

_yt_has_srt() {
  local vid_id="$1"
  [ -n "$vid_id" ] && find "$_media_dir" -type f -name '*.srt' | grep -F "[${vid_id}]" | grep -q .
}

_yt_fetch_subs() {
  local url="$1"
  local raw_langs="${2:-es,ru}"
  local langs
  langs="$(_yt_norm_langs "$raw_langs")"

  local manual_sel="" auto_sel="" item
  IFS=',' read -r -a parts <<< "$langs"
  for item in "${parts[@]}"; do
    manual_sel="${manual_sel:+${manual_sel},}${item}-orig,${item},${item}-.*"
    auto_sel="${auto_sel:+${auto_sel},}${item}"
  done

  _media_log "SUBS шаг 1 (orig/ручные): $manual_sel | $url"
  _yt_run \
    --skip-download --write-subs \
    --sub-langs "$manual_sel" --sub-format srt \
    --sleep-subtitles "$_media_sleep_subs" \
    -o "$_yt_video_tpl" \
    "$url" || true

  local vid_id
  vid_id="$(yt-dlp --skip-download --print id "$url" 2>/dev/null | tail -n 1)"

  if ! _yt_has_srt "$vid_id"; then
    sleep 2
    _media_log "SUBS шаг 2 (авто): $auto_sel | id=${vid_id:-unknown}"
    _yt_run \
      --skip-download --write-auto-subs \
      --sub-langs "$auto_sel" --sub-format srt \
      --sleep-subtitles "$_media_sleep_subs" \
      -o "$_yt_video_tpl" \
      "$url" || true
  fi

  if ! _yt_has_srt "$vid_id"; then
    sleep 2
    _media_log "SUBS шаг 3 (fallback .*-orig): id=${vid_id:-unknown}"
    _yt_run \
      --skip-download --write-subs --write-auto-subs \
      --sub-langs ".*-orig" --sub-format srt \
      --sleep-subtitles "$_media_sleep_subs" \
      -o "$_yt_video_tpl" \
      "$url" || true
  fi
}

yt-dl() {
  case "${1:-}" in
    -h|--help)
      _help_render "yt-dl" \
        "Скачивает видео с YouTube в <автор>/... (MP4 + JPG превью) или аудио в MP3 (с обложкой внутри)." \
        "yt-dl [-h|--help] [высота|mp3] <URL>" \
        "  высота|mp3  Потолок разрешения (по умолчанию: 1080) или mp3
  URL         Ссылка на видео
  -h, --help  Показать эту справку" \
        "  yt-dl https://youtu.be/hBJ4BWhP0OE
  yt-dl 720 https://youtu.be/hBJ4BWhP0OE
  yt-dl mp3 https://youtu.be/hBJ4BWhP0OE"
      return 0
      ;;
  esac

  local mode="1080"
  local url=""
  if [ "$#" -eq 1 ]; then
    url="$1"
  else
    mode="${1:-1080}"
    url="${2:-}"
  fi
  [ -z "$url" ] && { echo "Укажи URL (yt-dl -h для справки)" >&2; return 1; }

  mkdir -p "$_media_dir"
  _media_log "DL старт (${mode}): $url"
  if [ "$mode" = "mp3" ]; then
    _yt_run -x --audio-format mp3 --audio-quality 0 \
      --embed-thumbnail --add-metadata \
      -o "$_yt_video_tpl" \
      "$url"
  else
    local thumb_args=()
    if [ "$_media_thumb" = "1" ]; then
      thumb_args=(--write-thumbnail --convert-thumbnails jpg)
    fi
    _yt_run \
      -f "bv*[height<=${mode}][vcodec^=avc1]+ba[ext=m4a]/b[ext=mp4]" \
      --merge-output-format mp4 \
      "${thumb_args[@]}" \
      -o "$_yt_video_tpl" \
      "$url"
  fi
}

yt-thumb() {
  case "${1:-}" in
    -h|--help)
      _help_render "yt-thumb" \
        "Скачивает превью (обложку) видео в JPG в папку автора без загрузки ролика." \
        "yt-thumb [-h|--help] <URL>" \
        "  -h, --help  Показать эту справку" \
        "  yt-thumb https://youtu.be/hBJ4BWhP0OE"
      return 0
      ;;
  esac

  local url="${1:-}"
  [ -z "$url" ] && { echo "Укажи URL" >&2; return 1; }

  mkdir -p "$_media_dir"
  _media_log "THUMB старт: $url"
  _yt_run --skip-download --write-thumbnail --convert-thumbnails jpg \
    -o "$_yt_video_tpl" \
    "$url"
}

yt-subs() {
  case "${1:-}" in
    -h|--help)
      _help_render "yt-subs" \
        "Докачивает субтитры в SRT (сначала orig/ручные, затем авто, в крайнем случае любой *-orig)." \
        "yt-subs [-h|--help] <URL> [langs]" \
        "  URL         Ссылка на видео
  langs       Языки через запятую (по умолчанию: es,ru; sp -> es)
  -h, --help  Показать эту справку" \
        "  yt-subs https://youtu.be/TA_SWxyxDjM sp,ru
  yt-subs https://youtu.be/TA_SWxyxDjM en,ru"
      return 0
      ;;
  esac

  local url="${1:-}"
  local langs="${2:-es,ru}"
  [ -z "$url" ] && { echo "Укажи URL" >&2; return 1; }

  mkdir -p "$_media_dir"
  _yt_fetch_subs "$url" "$langs"
}

yt-subs-list() {
  case "${1:-}" in
    -h|--help)
      _help_render "yt-subs-list" \
        "Показывает список доступных ручных и автосубтитров видео без скачивания." \
        "yt-subs-list [-h|--help] <URL>" \
        "  URL         Ссылка на видео
  -h, --help  Показать эту справку" \
        "  yt-subs-list https://youtu.be/Fc9sszKVQ1Q"
      return 0
      ;;
  esac

  local url="${1:-}"
  [ -z "$url" ] && { echo "Укажи URL" >&2; return 1; }

  _media_log "SUBS-LIST старт: $url"
  yt-dlp \
    --js-runtimes node \
    --remote-components ejs:github \
    --socket-timeout 15 \
    --retries 3 \
    --sleep-requests "$_media_sleep_reqs" \
    --skip-download \
    --list-subs \
    "$url"
}

yt-pl() {
  case "${1:-}" in
    -h|--help)
      _help_render "yt-pl" \
        "Скачивает плейлист в <автор>/<плейлист>/ с нумерацией, превью и архивом загрузок." \
        "yt-pl [-h|--help] <URL> [высота]" \
        "  URL         Ссылка на плейлист
  высота      Потолок разрешения (по умолчанию: 1080)
  -h, --help  Показать эту справку" \
        "  yt-pl 'https://youtube.com/playlist?list=...' 720"
      return 0
      ;;
  esac

  local url="${1:-}"
  local height="${2:-1080}"
  [ -z "$url" ] && { echo "Укажи URL плейлиста" >&2; return 1; }

  mkdir -p "$_media_dir"
  _media_log "PL старт (${height}p): $url"
  local thumb_args=()
  if [ "$_media_thumb" = "1" ]; then
    thumb_args=(--write-thumbnail --convert-thumbnails jpg)
  fi
  _yt_run \
    --yes-playlist -i \
    --download-archive "$_media_dir/archive.txt" \
    -f "bv*[height<=${height}][vcodec^=avc1]+ba[ext=m4a]/b[ext=mp4]" \
    --merge-output-format mp4 \
    "${thumb_args[@]}" \
    -o "$_yt_pl_tpl" \
    "$url"
}

vid-cut() {
  case "${1:-}" in
    -h|--help)
      _help_render "vid-cut" \
        "Нарезает фрагмент видео через ffmpeg (remux -c copy без перекодирования)." \
        "vid-cut [-h|--help] <файл> <старт> <конец> [выход]" \
        "  файл        Исходный медиафайл
  старт       Начало (например: 00:05:10 или 310)
  конец       Конец (например: 00:12:00)
  выход       Имя выходного файла (по умолчанию: <имя>.cut.<ext>)
  -h, --help  Показать эту справку" \
        "  vid-cut lecture.mp4 00:02:00 00:15:30"
      return 0
      ;;
  esac

  local src="${1:-}" start="${2:-}" end="${3:-}"
  [ -f "$src" ] && [ -n "$start" ] && [ -n "$end" ] || { echo "Формат: vid-cut <файл> <старт> <конец> [выход]" >&2; return 1; }

  local ext="${src##*.}"
  local base="${src%.*}"
  local out="${4:-${base}.cut.${ext}}"
  ffmpeg -hide_banner -loglevel error -ss "$start" -to "$end" -i "$src" -c copy "$out" && echo "Готово: $out"
}

vid-snap() {
  case "${1:-}" in
    -h|--help)
      _help_render "vid-snap" \
        "Сохраняет кадр из видео по таймкоду в JPG." \
        "vid-snap [-h|--help] <файл> [таймкод] [выход.jpg]" \
        "  файл        Исходный медиафайл
  таймкод     Позиция кадра (по умолчанию: 00:01:00)
  выход.jpg   Имя файла (по умолчанию: <имя>.snap.jpg)
  -h, --help  Показать эту справку" \
        "  vid-snap lecture.mp4 00:03:15"
      return 0
      ;;
  esac

  local src="${1:-}" ts="${2:-00:01:00}"
  [ -f "$src" ] || { echo "Файл не найден: $src" >&2; return 1; }

  local base="${src%.*}"
  local out="${3:-${base}.snap.jpg}"
  ffmpeg -hide_banner -loglevel error -ss "$ts" -i "$src" -vframes 1 -q:v 2 "$out" && echo "Готово: $out"
}

vid-swap-audio() {
  case "${1:-}" in
    -h|--help)
      _help_render "vid-swap-audio" \
        "Заменяет аудиодорожку в видео без перекодирования картинки." \
        "vid-swap-audio [-h|--help] <видео> <аудио> [выход]" \
        "  видео       Исходное видео
  аудио       Новый аудиофайл (m4a/opus/mp3)
  выход       Итоговый файл (по умолчанию: <имя>.audio.<ext>)
  -h, --help  Показать эту справку" \
        "  vid-swap-audio video.mp4 audio_ru.m4a"
      return 0
      ;;
  esac

  local vid="${1:-}" aud="${2:-}"
  [ -f "$vid" ] && [ -f "$aud" ] || { echo "Формат: vid-swap-audio <видео> <аудио> [выход]" >&2; return 1; }

  local ext="${vid##*.}"
  local base="${vid%.*}"
  local out="${3:-${base}.audio.${ext}}"
  ffmpeg -hide_banner -loglevel error -i "$vid" -i "$aud" \
    -map 0:v -map 1:a:0 -c:v copy -c:a copy "$out" && echo "Готово: $out"
}

vid-subs() {
  case "${1:-}" in
    -h|--help)
      _help_render "vid-subs" \
        "Упаковывает видео и 1-2 SRT-дорожки в MKV с тегами языков (eng/rus)." \
        "vid-subs [-h|--help] <видео> <en.srt> [ru.srt] [выход.mkv]" \
        "  видео       Исходное видео
  en.srt      Английские субтитры
  ru.srt      Опционально: русские субтитры
  выход.mkv   Итоговый MKV (по умолчанию: <имя>.dual.mkv)
  -h, --help  Показать эту справку" \
        "  vid-subs game.mp4 game.en-orig.srt game.ru-orig.srt"
      return 0
      ;;
  esac

  local vid="${1:-}" en_sub="${2:-}" ru_sub="${3:-}"
  [ -f "$vid" ] && [ -f "$en_sub" ] || { echo "Формат: vid-subs <видео> <en.srt> [ru.srt] [выход.mkv]" >&2; return 1; }

  local base="${vid%.*}"
  local out="${4:-${base}.dual.mkv}"
  if [ -n "$ru_sub" ] && [ -f "$ru_sub" ]; then
    ffmpeg -hide_banner -loglevel error \
      -i "$vid" -i "$en_sub" -i "$ru_sub" \
      -map 0:v -map 0:a? -map 1:s -map 2:s \
      -c:v copy -c:a copy -c:s srt \
      -metadata:s:s:0 language=eng -metadata:s:s:0 title="English" \
      -metadata:s:s:1 language=rus -metadata:s:s:1 title="Russian" \
      "$out"
  else
    ffmpeg -hide_banner -loglevel error \
      -i "$vid" -i "$en_sub" \
      -map 0:v -map 0:a? -map 1:s \
      -c:v copy -c:a copy -c:s srt \
      -metadata:s:s:0 language=eng -metadata:s:s:0 title="English" \
      "$out"
  fi && echo "Готово: $out"
}

vid-info() {
  case "${1:-}" in
    -h|--help)
      _help_render "vid-info" \
        "Показывает потоки, кодеки, разрешение и языки аудио/субтитров через ffprobe." \
        "vid-info [-h|--help] <файл>" \
        "  -h, --help  Показать эту справку" \
        "  vid-info video.dual.mkv"
      return 0
      ;;
  esac

  local f="${1:-}"
  [ -f "$f" ] || { echo "Файл не найден: $f" >&2; return 1; }
  ffprobe -v error -show_entries stream=index,codec_type,codec_name,width,height:stream_tags=language,title "$f"
}

srt-text() {
  case "${1:-}" in
    -h|--help)
      _help_render "srt-text" \
        "Извлекает из SRT чистый текст без номеров строк и таймкодов." \
        "srt-text [-h|--help] <файл.srt>" \
        "  -h, --help  Показать эту справку" \
        "  srt-text lecture.en-orig.srt"
      return 0
      ;;
  esac

  local f="${1:-}"
  [ -f "$f" ] || { echo "Файл не найден: $f" >&2; return 1; }
  sed -e 's/\r$//' "$f" | grep -vE '^[0-9]+$|-->|^$'
}

yt-clean() {
  case "${1:-}" in
    -h|--help)
      _help_render "yt-clean" \
        "Рекурсивно удаляет временные файлы загрузок (.f*, .part, .ytdl) в каталоге yt." \
        "yt-clean [-h|--help]" \
        "  -h, --help  Показать эту справку" \
        "  yt-clean"
      return 0
      ;;
  esac

  find "$_media_dir" -type f \( -name '*.f[0-9]*' -o -name '*.part' -o -name '*.ytdl' \) -delete
  _media_log "Временные файлы в $_media_dir очищены"
}

yt-dl-subs() {
  case "${1:-}" in
    -h|--help)
      _help_render "yt-dl-subs" \
        "Скачивает видео, субтитры в SRT (orig -> авто -> любой orig) и собирает MKV с обложкой." \
        "yt-dl-subs [-h|--help] [высота] <URL> [langs] [--no-mkv]" \
        "  высота      Потолок разрешения (по умолчанию: 1080)
  URL         Ссылка на видео
  langs       Языки (по умолчанию: es,ru; sp -> es)
  --no-mkv    Оставить отдельный MP4 и SRT без упаковки в MKV
  -h, --help  Показать эту справку" \
        "  yt-dl-subs https://youtu.be/TA_SWxyxDjM sp,ru
  yt-dl-subs 720 https://youtu.be/TA_SWxyxDjM en,ru --no-mkv"
      return 0
      ;;
  esac

  local height="1080"
  local url=""
  local langs="es,ru"
  local make_mkv=1

  local arg
  for arg in "$@"; do
    case "$arg" in
      --no-mkv) make_mkv=0 ;;
      http://*|https://*) url="$arg" ;;
      [0-9][0-9][0-9]|[0-9][0-9][0-9][0-9]) height="$arg" ;;
      *) [ -n "$url" ] && langs="$arg" ;;
    esac
  done

  [ -z "$url" ] && { echo "Укажи URL (yt-dl-subs -h для справки)" >&2; return 1; }

  mkdir -p "$_media_dir"
  local embed_args=()
  if [ "$_media_thumb" = "1" ]; then
    embed_args=(--embed-thumbnail --embed-metadata)
  fi

  _media_log "VIDEO старт (${height}p, langs=${langs}): $url"
  if ! _yt_run \
    -f "bv*[height<=${height}][vcodec^=avc1]+ba[ext=m4a]/b[ext=mp4]" \
    --merge-output-format mp4 \
    "${embed_args[@]}" \
    -o "$_yt_video_tpl" \
    "$url"; then
    _media_log "WARN: ошибка загрузки видео/метаданных, пробую собрать MKV из того, что есть"
  fi

  _yt_fetch_subs "$url" "$langs"

  [ "$make_mkv" -eq 0 ] && return 0

  local vid_id
  vid_id="$(yt-dlp --skip-download --print id "$url" 2>/dev/null | tail -n 1)"
  [ -z "$vid_id" ] && return 0

  local mp4_file primary_srt ru_srt thumb_file out_mkv
  mp4_file="$(_yt_find_by_id "$vid_id" ".mp4")"
  primary_srt="$(find "$_media_dir" -type f \( -name '*.en*.srt' -o -name '*.es*.srt' \) | grep -F "[${vid_id}]" | head -n 1)"
  [ -z "$primary_srt" ] && primary_srt="$(_yt_find_by_id "$vid_id" ".srt")"
  ru_srt="$(find "$_media_dir" -type f -name '*.ru*.srt' | grep -F "[${vid_id}]" | head -n 1)"
  thumb_file="$(find "$_media_dir" -type f \( -name '*.webp' -o -name '*.jpg' -o -name '*.png' \) | grep -F "[${vid_id}]" | head -n 1)"

  if [ -z "$mp4_file" ]; then
    _media_log "Пропуск MKV: не найден MP4 для [$vid_id]"
    return 0
  fi

  out_mkv="${mp4_file%.mp4}.mkv"

  local -a inputs=(-i "$mp4_file")
  local -a maps=(-map 0:v -map 0:a?)
  local -a opts=(-c:v copy -c:a copy)
  local sub_idx=0
  local has_thumb=0

  if [ -n "$primary_srt" ] && [ -f "$primary_srt" ]; then
    inputs+=(-i "$primary_srt")
    maps+=(-map "$((${#inputs[@]} - 1)):s")
    opts+=(-metadata:s:s:${sub_idx} language=eng -metadata:s:s:${sub_idx} title="Primary")
    sub_idx=$((sub_idx + 1))
  fi

  if [ -n "$ru_srt" ] && [ -f "$ru_srt" ]; then
    inputs+=(-i "$ru_srt")
    maps+=(-map "$((${#inputs[@]} - 1)):s")
    opts+=(-metadata:s:s:${sub_idx} language=rus -metadata:s:s:${sub_idx} title="Russian")
    sub_idx=$((sub_idx + 1))
  fi

  if [ "$sub_idx" -gt 0 ]; then
    opts+=(-c:s srt)
  fi

  if [ -n "$thumb_file" ] && [ -f "$thumb_file" ]; then
    local vid_streams
    vid_streams="$(ffprobe -v error -select_streams v -show_entries stream=index -of csv=p=0 "$mp4_file" | wc -l | tr -d ' ')"
    vid_streams="${vid_streams:-1}"
    inputs+=(-i "$thumb_file")
    maps+=(-map "$((${#inputs[@]} - 1)):v")
    opts+=(-disposition:v:${vid_streams} attached_pic)
    has_thumb=1
  fi

  _media_log "MKV сборка: $out_mkv (subs=${sub_idx}, thumb=${has_thumb})"
  if ffmpeg -hide_banner -loglevel error \
    "${inputs[@]}" \
    "${maps[@]}" \
    "${opts[@]}" \
    "$out_mkv"; then
    _media_log "Готово: $out_mkv"
  else
    _media_log "WARN: не удалось собрать MKV для [$vid_id], оставляю исходные файлы"
  fi
}

