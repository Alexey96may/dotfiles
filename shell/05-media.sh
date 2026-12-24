_media_dir="${YT_DIR:-$HOME/storage/downloads/yt}"
_media_thumb="${YT_THUMB:-1}"

_yt_video_tpl="%(uploader,channel)s/%(title)s [%(id)s].%(ext)s"
_yt_pl_tpl="%(uploader,channel)s/%(playlist_title)s/%(playlist_index)02d - %(title)s [%(height)sp].%(ext)s"

_yt_run() {
  yt-dlp \
    --js-runtimes node \
    --remote-components ejs:github \
    --socket-timeout 15 \
    --retries 5 \
    -P "$_media_dir" \
    "$@"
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
  _yt_run --skip-download --write-thumbnail --convert-thumbnails jpg \
    -o "$_yt_video_tpl" \
    "$url"
}

yt-subs() {
  case "${1:-}" in
    -h|--help)
      _help_render "yt-subs" \
        "Докачивает субтитры в SRT в папку автора без повторного скачивания видео." \
        "yt-subs [-h|--help] <URL> [langs]" \
        "  URL         Ссылка на видео
  langs       Коды языков (по умолчанию: en-orig,ru-orig)
  -h, --help  Показать эту справку" \
        "  yt-subs https://youtu.be/TA_SWxyxDjM
  yt-subs https://youtu.be/TA_SWxyxDjM ru-orig"
      return 0
      ;;
  esac

  local url="${1:-}"
  local langs="${2:-en-orig,ru-orig}"
  [ -z "$url" ] && { echo "Укажи URL" >&2; return 1; }

  mkdir -p "$_media_dir"
  _yt_run \
    --skip-download --write-auto-subs --write-subs \
    --sub-langs "$langs" --sub-format srt \
    -o "$_yt_video_tpl" \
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
  echo "Временные файлы в $_media_dir очищены"
}

yt-dl-subs() {
  case "${1:-}" in
    -h|--help)
      _help_render "yt-dl-subs" \
        "Скачивает видео в MP4, субтитры в SRT и опционально упаковывает их в MKV." \
        "yt-dl-subs [-h|--help] [высота] <URL> [langs] [--mkv]" \
        "  высота      Потолок разрешения (по умолчанию: 1080)
  URL         Ссылка на видео
  langs       Языки субтитров (по умолчанию: en-orig,ru-orig)
  --mkv       Сразу собрать <имя>.dual.mkv через vid-subs
  -h, --help  Показать эту справку" \
        "  yt-dl-subs https://youtu.be/TA_SWxyxDjM
  yt-dl-subs 720 https://youtu.be/TA_SWxyxDjM en-orig --mkv"
      return 0
      ;;
  esac

  local height="1080"
  local url=""
  local langs="en-orig,ru-orig"
  local make_mkv=0

  local arg
  for arg in "$@"; do
    case "$arg" in
      --mkv) make_mkv=1 ;;
      http://*|https://*) url="$arg" ;;
      [0-9][0-9][0-9]|[0-9][0-9][0-9][0-9]) height="$arg" ;;
      *) [ -n "$url" ] && langs="$arg" ;;
    esac
  done

  [ -z "$url" ] && { echo "Укажи URL (yt-dl-subs -h для справки)" >&2; return 1; }

  mkdir -p "$_media_dir"
  local thumb_args=()
  if [ "$_media_thumb" = "1" ]; then
    thumb_args=(--write-thumbnail --convert-thumbnails jpg)
  fi

  _yt_run \
    -f "bv*[height<=${height}][vcodec^=avc1]+ba[ext=m4a]/b[ext=mp4]" \
    --merge-output-format mp4 \
    --write-auto-subs --write-subs \
    --sub-langs "$langs" --sub-format srt \
    "${thumb_args[@]}" \
    -o "$_yt_video_tpl" \
    "$url" || return $?

  if [ "$make_mkv" -eq 1 ]; then
    local vid_id
    vid_id="$(yt-dlp --skip-download --print id "$url" 2>/dev/null | tail -n 1)"
    [ -z "$vid_id" ] && return 0

    local mp4_file en_srt ru_srt
    mp4_file="$(find "$_media_dir" -type f -name "*[${vid_id}].mp4" | head -n 1)"
    en_srt="$(find "$_media_dir" -type f -name "*[${vid_id}].en*.srt" | head -n 1)"
    ru_srt="$(find "$_media_dir" -type f -name "*[${vid_id}].ru*.srt" | head -n 1)"

    if [ -n "$mp4_file" ] && [ -n "$en_srt" ]; then
      vid-subs "$mp4_file" "$en_srt" "$ru_srt"
    else
      echo "Пропуск --mkv: не найден MP4 или английский SRT для [$vid_id]" >&2
    fi
  fi
}

