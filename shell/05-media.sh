#!/usr/bin/env bash
# 05-media.sh — загрузка YouTube (yt-dlp + node + ejs:github) и работа с видео/субтитрами (ffmpeg).

_media_dir="${YT_DIR:-$HOME/storage/downloads/yt}"
_media_thumb="${YT_THUMB:-1}"
_media_log_file="${YT_LOG_FILE:-}"
_media_sleep_subs="${YT_SLEEP_SUBS:-5}"
_media_sleep_reqs="${YT_SLEEP_REQS:-1}"
_media_subs_fallback_orig="${YT_SUBS_FALLBACK_ORIG:-0}"
_media_proxy="${YT_PROXY:-}"

_yt_video_tpl="%(uploader,channel)s/%(title)s [%(id)s].%(ext)s"
_yt_pl_tpl="%(uploader,channel)s/%(playlist_title)s/%(playlist_index)02d - %(title)s [%(id)s] [%(height)sp].%(ext)s"

_media_log() {
  local line="[$(date '+%H:%M:%S')] $*"
  printf '%s\n' "$line" >&2
  if [ -n "$_media_log_file" ]; then
    mkdir -p "$(dirname "$_media_log_file")"
    printf '%s\n' "$line" >> "$_media_log_file"
  fi
}

_yt_fmt_height() {
  local height="${1:-1080}"
  printf 'bv*[height<=%s][vcodec^=avc1]+ba[ext=m4a]/bv*[height<=%s]+ba/b[height<=%s]' "$height" "$height" "$height"
}

_yt_run() {
  local -a proxy_args=()
  [ -n "$_media_proxy" ] && proxy_args=(--proxy "$_media_proxy")
  yt-dlp \
    --js-runtimes node \
    --remote-components ejs:github \
    --socket-timeout 15 \
    --retries 5 \
    --sleep-requests "$_media_sleep_reqs" \
    --newline \
    --print after_move:filepath \
    "${proxy_args[@]}" \
    -P "$_media_dir" \
    "$@"
}

_yt_get_id() {
  local url="$1"
  local -a proxy_args=()
  [ -n "$_media_proxy" ] && proxy_args=(--proxy "$_media_proxy")
  yt-dlp --skip-download --no-warnings "${proxy_args[@]}" --print id "$url" 2>/dev/null | tail -n 1
}

_yt_lang_tag() {
  case "$1" in
    en) printf 'eng' ;;
    ru) printf 'rus' ;;
    es) printf 'spa' ;;
    fr) printf 'fra' ;;
    el) printf 'ell' ;;
    uk) printf 'ukr' ;;
    *)  printf '%s' "$1" ;;
  esac
}

_yt_norm_langs() {
  local raw="${1:-es,ru}"
  local out="" item code
  local -a parts=()
  IFS=',' read -r -a parts <<< "$raw"
  for item in "${parts[@]}"; do
    code="${item//[[:space:]]/}"
    code="${code,,}"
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

_yt_sub_prefix_patterns() {
  local raw="${1:-en}"
  local code
  code="$(_yt_norm_langs "$raw")"
  code="${code%%,*}"
  [ -z "$code" ] && return 1
  printf '%s,%s-orig,%s-.*,%s_.*\n' "$code" "$code" "$code" "$code"
}

_yt_list_subs_matching() {
  local url="$1"
  local prefix="$2"
  local -a proxy_args=()
  [ -n "$_media_proxy" ] && proxy_args=(--proxy "$_media_proxy")

  local norm
  norm="$(_yt_norm_langs "$prefix")"
  norm="${norm%%,*}"

  yt-dlp \
    --js-runtimes node \
    --remote-components ejs:github \
    --socket-timeout 15 \
    --retries 3 \
    --sleep-requests "$_media_sleep_reqs" \
    "${proxy_args[@]}" \
    --skip-download \
    --list-subs \
    "$url" 2>/dev/null \
    | awk -v pfx="$norm" '
      /^\[info\] Available subtitles for / { section="manual"; next }
      /^\[info\] Automatic captions for /  { section="auto"; next }
      /^Language[[:space:]]+formats/        { next }
      /^-+/                                 { next }
      section != "" && $1 ~ ("^" pfx "($|[-_])") {
        printf "[%-6s] %s\n", section, $0
      }
    '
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

_yt_pick_srt_for_lang() {
  local vid_id="$1"
  local lang="$2"
  [ -z "$vid_id" ] || [ -z "$lang" ] && return 0

  local norm matches file
  norm="$(_yt_norm_langs "$lang")"
  norm="${norm%%,*}"
  matches="$(find "$_media_dir" -type f -name '*.srt' | grep -F "[${vid_id}]" | sort)"
  [ -z "$matches" ] && return 0

  for pattern in ".${norm}-orig.srt" ".${norm}.srt"; do
    file="$(printf '%s\n' "$matches" | grep -F "$pattern" | head -n 1)"
    if [ -n "$file" ] && [ -f "$file" ]; then
      printf '%s' "$file"
      return 0
    fi
  done

  file="$(printf '%s\n' "$matches" | grep -E "\\.${norm}(-[^.]*)?\\.srt$" | head -n 1)"
  [ -n "$file" ] && [ -f "$file" ] && printf '%s' "$file"
}

_yt_fetch_subs() {
  local url="$1"
  local raw_langs="${2:-es,ru}"
  local allow_orig_fallback="${3:-$_media_subs_fallback_orig}"
  local langs
  langs="$(_yt_norm_langs "$raw_langs")"

  local manual_sel="" auto_sel="" item
  local -a parts=()
  IFS=',' read -r -a parts <<< "$langs"
  for item in "${parts[@]}"; do
    manual_sel="${manual_sel:+${manual_sel},}${item}-orig,${item},${item}-.*,${item}_.*"
    auto_sel="${auto_sel:+${auto_sel},}${item},${item}-orig"
  done

  _media_log "SUBS шаг 1 (orig/ручные): $manual_sel | $url"
  _yt_run \
    --skip-download --write-subs \
    --sub-langs "$manual_sel" --sub-format srt \
    --sleep-subtitles "$_media_sleep_subs" \
    -o "$_yt_video_tpl" \
    "$url" || true

  local vid_id
  vid_id="$(_yt_get_id "$url")"

  local missing_auto=""
  for item in "${parts[@]}"; do
    if [ -z "$(_yt_pick_srt_for_lang "$vid_id" "$item")" ]; then
      missing_auto="${missing_auto:+${missing_auto},}${item}"
    fi
  done

  if [ -n "$missing_auto" ]; then
    sleep 2
    _media_log "SUBS шаг 2 (авто): $missing_auto | id=${vid_id:-unknown}"
    _yt_run \
      --skip-download --write-auto-subs \
      --sub-langs "$missing_auto" --sub-format srt \
      --sleep-subtitles "$_media_sleep_subs" \
      -o "$_yt_video_tpl" \
      "$url" || true
  fi

  if [ "$allow_orig_fallback" = "1" ] && ! _yt_has_srt "$vid_id"; then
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

_yt_assemble_mkv() {
  local mp4_file="$1"
  local langs_raw="${2:-}"
  local thumb_file="${3:-}"
  local vid_id="${4:-}"

  [ -n "$mp4_file" ] && [ -f "$mp4_file" ] || return 1

  local out_mkv="${mp4_file%.mp4}.mkv"

  local -a inputs=(-i "$mp4_file")
  local -a maps=(-map 0:v -map 0:a?)
  local -a opts=(-c:v copy -c:a copy)
  local input_idx=1
  local sub_idx=0
  local has_thumb=0

  if [ -n "$langs_raw" ]; then
    local langs item sub_path lang_tag
    local -a parts=()
    langs="$(_yt_norm_langs "$langs_raw")"
    IFS=',' read -r -a parts <<< "$langs"
    for item in "${parts[@]}"; do
      sub_path="$(_yt_pick_srt_for_lang "$vid_id" "$item")"
      if [ -n "$sub_path" ] && [ -f "$sub_path" ]; then
        lang_tag="$(_yt_lang_tag "$item")"
        inputs+=(-i "$sub_path")
        maps+=(-map "${input_idx}:s")
        opts+=(-metadata:s:s:${sub_idx} "language=${lang_tag}" -metadata:s:s:${sub_idx} "title=${item}")
        input_idx=$((input_idx + 1))
        sub_idx=$((sub_idx + 1))
      fi
    done
  fi

  if [ "$sub_idx" -gt 0 ]; then
    opts+=(-c:s srt)
  fi

  if [ -n "$thumb_file" ] && [ -f "$thumb_file" ]; then
    local vid_streams
    vid_streams="$(ffprobe -v error -select_streams v -show_entries stream=index -of csv=p=0 "$mp4_file" | wc -l)"
    vid_streams="${vid_streams//[[:space:]]/}"
    vid_streams="${vid_streams:-1}"
    inputs+=(-i "$thumb_file")
    maps+=(-map "${input_idx}:v")
    opts+=(-disposition:v:${vid_streams} attached_pic)
    input_idx=$((input_idx + 1))
    has_thumb=1
  fi

  local tmp_mkv="${out_mkv%.mkv}.tmp.$$.mkv"
  _media_log "MKV сборка: $out_mkv (subs=${sub_idx}, thumb=${has_thumb})"
  if ffmpeg -hide_banner -loglevel error \
    "${inputs[@]}" \
    "${maps[@]}" \
    "${opts[@]}" \
    "$tmp_mkv" && mv -f "$tmp_mkv" "$out_mkv"; then
    _media_log "Готово: $out_mkv"
    return 0
  fi

  rm -f "$tmp_mkv"
  _media_log "WARN: не удалось собрать MKV для [${vid_id:-unknown}], оставляю исходные файлы"
  return 1
}

yt-video() {
  case "${1:-}" in
    -h|--help)
      _help_render "yt-video" \
        "Скачивает только видео (MP4 + JPG превью) без субтитров и упаковки в MKV." \
        "yt-video [-h|--help] [высота] <URL>" \
        "  высота      Потолок разрешения (по умолчанию: 1080)
  URL         Ссылка на видео
  -h, --help  Показать эту справку" \
        "  yt-video 480 https://youtu.be/OX-1qOljeUY"
      return 0
      ;;
  esac

  local height="1080" url=""
  if [ "$#" -eq 1 ]; then
    url="$1"
  else
    height="${1:-1080}"
    url="${2:-}"
  fi
  [ -z "$url" ] && { echo "Укажи URL" >&2; return 1; }

  mkdir -p "$_media_dir"
  local thumb_args=()
  [ "$_media_thumb" = "1" ] && thumb_args=(--write-thumbnail --convert-thumbnails jpg)

  _media_log "VIDEO-ONLY (${height}p): $url"
  _yt_run \
    -f "$(_yt_fmt_height "$height")" \
    --merge-output-format mp4 \
    "${thumb_args[@]}" \
    -o "$_yt_video_tpl" \
    "$url"
}

yt-sub-one() {
  case "${1:-}" in
    -h|--help)
      _help_render "yt-sub-one" \
        "Качает один язык SRT (сначала ручные/варианты по префиксу, при промахе — авто с паузой)." \
        "yt-sub-one [-h|--help] <URL|ID> <lang> [sleep_auto]" \
        "  URL|ID      Ссылка или 11-символьный ID видео
  lang        Начало/код языка (fr, en, ru, es, sp -> es)
  sleep_auto  Пауза перед автосубтитрами (по умолчанию: 8)" \
        "  yt-sub-one https://youtu.be/OX-1qOljeUY en 10"
      return 0
      ;;
  esac

  local target="${1:-}"
  local lang
  lang="$(_yt_norm_langs "${2:-en}")"
  lang="${lang%%,*}"
  local sleep_auto="${3:-8}"
  [ -z "$target" ] && { echo "Формат: yt-sub-one <URL|ID> <lang> [sleep_auto]" >&2; return 1; }

  local url="$target" vid_id=""
  if [[ "$target" =~ ^https?:// ]]; then
    vid_id="$(_yt_get_id "$url")"
  else
    vid_id="$target"
    url="https://youtu.be/${vid_id}"
  fi

  mkdir -p "$_media_dir"
  if [ -n "$vid_id" ] && [ -n "$(_yt_pick_srt_for_lang "$vid_id" "$lang")" ]; then
    _media_log "SUB [${lang}] уже есть для [${vid_id}]"
    return 0
  fi

  local patterns
  patterns="$(_yt_sub_prefix_patterns "$lang")"

  _media_log "SUB [${lang}*] ручные: $url"
  _yt_run \
    --skip-download --write-subs \
    --sub-langs "$patterns" --sub-format srt \
    --sleep-subtitles "$_media_sleep_subs" \
    -o "$_yt_video_tpl" \
    "$url" || true

  [ -z "$vid_id" ] && vid_id="$(_yt_get_id "$url")"
  if [ -n "$vid_id" ] && [ -n "$(_yt_pick_srt_for_lang "$vid_id" "$lang")" ]; then
    return 0
  fi

  sleep "$sleep_auto"
  _media_log "SUB [${lang}] авто: $url"
  _yt_run \
    --skip-download --write-auto-subs \
    --sub-langs "$lang" --sub-format srt \
    --sleep-subtitles "$_media_sleep_subs" \
    -o "$_yt_video_tpl" \
    "$url" || true
}

yt-subs-find() {
  case "${1:-}" in
    -h|--help)
      _help_render "yt-subs-find" \
        "Ищет доступные ручные и автосубтитры по началу кода языка (например: en -> en, en-US, en-GB, en-orig)." \
        "yt-subs-find [-h|--help] <URL> <prefix> [--fetch] [--auto]" \
        "  URL         Ссылка на видео
  prefix      Начало кода языка (en, fr, es, el, ru; sp -> es)
  --fetch     Сразу скачать найденные варианты в SRT по префиксу
  --auto      Вместе с --fetch разрешить автосубтитры (по умолчанию только ручные)" \
        "  yt-subs-find https://youtu.be/CZ157ewicGU en
  yt-subs-find https://youtu.be/CZ157ewicGU fr --fetch --auto"
      return 0
      ;;
  esac

  local url="" prefix="en" do_fetch=0 allow_auto=0 arg
  for arg in "$@"; do
    case "$arg" in
      --fetch) do_fetch=1 ;;
      --auto)  allow_auto=1 ;;
      http://*|https://*) url="$arg" ;;
      *) [ -n "$url" ] && prefix="$arg" ;;
    esac
  done
  [ -z "$url" ] && { echo "Формат: yt-subs-find <URL> <prefix> [--fetch] [--auto]" >&2; return 1; }

  local norm patterns
  norm="$(_yt_norm_langs "$prefix")"
  norm="${norm%%,*}"
  patterns="$(_yt_sub_prefix_patterns "$norm")"

  _media_log "SUBS-FIND [${norm}*] : $url"
  local found
  found="$(_yt_list_subs_matching "$url" "$norm")"
  if [ -z "$found" ]; then
    echo "Совпадений по префиксу '${norm}' не найдено."
    return 1
  fi
  printf '%s\n' "$found"

  if [ "$do_fetch" -eq 1 ]; then
    mkdir -p "$_media_dir"
    local write_flags=(--write-subs)
    [ "$allow_auto" -eq 1 ] && write_flags=(--write-subs --write-auto-subs)

    _yt_run \
      --skip-download \
      "${write_flags[@]}" \
      --sub-langs "$patterns" \
      --sub-format srt \
      --sleep-subtitles "$_media_sleep_subs" \
      -o "$_yt_video_tpl" \
      "$url" || true
  fi
}

yt-mkv-pack() {
  case "${1:-}" in
    -h|--help)
      _help_render "yt-mkv-pack" \
        "Собирает или доупаковывает MKV из MP4/MKV и всех найденных локальных SRT без перекодирования." \
        "yt-mkv-pack [-h|--help] <файл.mkv|файл.mp4|ID|URL> [langs]" \
        "  langs       Опциональный порядок языков (например: fr,en,ru)" \
        "  yt-mkv-pack OX-1qOljeUY fr,en,ru"
      return 0
      ;;
  esac

  local target="${1:-}"
  local langs_order="${2:-}"
  [ -z "$target" ] && { echo "Укажи MKV, MP4, ID или URL" >&2; return 1; }

  local src_file="" vid_id=""
  if [ -f "$target" ]; then
    src_file="$target"
    [[ "$src_file" =~ \[([A-Za-z0-9_-]{11})\] ]] && vid_id="${BASH_REMATCH[1]}"
  elif [[ "$target" =~ ^https?:// ]]; then
    vid_id="$(_yt_get_id "$target")"
  else
    vid_id="$target"
  fi

  [ -z "$src_file" ] && [ -n "$vid_id" ] && src_file="$(_yt_find_by_id "$vid_id" ".mp4")"
  [ -z "$src_file" ] && [ -n "$vid_id" ] && src_file="$(_yt_find_by_id "$vid_id" ".mkv")"
  [ -z "$src_file" ] || [ ! -f "$src_file" ] && { echo "Не найден исходный файл для [$target]" >&2; return 1; }

  local -a srts=()
  if [ -n "$vid_id" ]; then
    if [ -n "$langs_order" ]; then
      local norm_langs l pick
      norm_langs="$(_yt_norm_langs "$langs_order")"
      IFS=',' read -r -a l_parts <<< "$norm_langs"
      for l in "${l_parts[@]}"; do
        pick="$(_yt_pick_srt_for_lang "$vid_id" "$l")"
        [ -n "$pick" ] && srts+=("$pick")
      done
    else
      mapfile -t srts < <(find "$_media_dir" -type f -name '*.srt' | grep -F "[${vid_id}]" | sort)
    fi
  fi

  local out_mkv="${src_file%.*}.mkv"
  local tmp_mkv="${out_mkv%.mkv}.tmp.$$.mkv"

  local -a inputs=(-i "$src_file")
  local -a maps=(-map 0:v -map 0:a?)
  local -a opts=(-c:v copy -c:a copy)
  local idx=1 s_idx=0 srt_path base lang_code lang_tag

  for srt_path in "${srts[@]}"; do
    [ -f "$srt_path" ] || continue
    base="${srt_path%.srt}"
    lang_code="${base##*.}"
    lang_code="${lang_code%-orig}"
    lang_tag="$(_yt_lang_tag "$lang_code")"

    inputs+=(-i "$srt_path")
    maps+=(-map "${idx}:s")
    opts+=(-metadata:s:s:${s_idx} "language=${lang_tag}" -metadata:s:s:${s_idx} "title=${lang_code}")
    idx=$((idx + 1))
    s_idx=$((s_idx + 1))
  done

  [ "$s_idx" -gt 0 ] && opts+=(-c:s srt)

  if [ "$src_file" = "$out_mkv" ]; then
    tmp_mkv="${out_mkv%.mkv}.repack.$$.mkv"
  fi

  _media_log "MKV-PACK: $(basename "$out_mkv") (subs=${s_idx})"
  if ffmpeg -hide_banner -loglevel error \
    "${inputs[@]}" \
    "${maps[@]}" \
    "${opts[@]}" \
    "$tmp_mkv" && mv -f "$tmp_mkv" "$out_mkv"; then
    _media_log "Готово: $out_mkv"
    return 0
  fi

  rm -f "$tmp_mkv"
  return 1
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
      -f "$(_yt_fmt_height "$mode")" \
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
        "Докачивает субтитры в SRT (сначала orig/ручные, затем авто по недостающим языкам)." \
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
  _yt_fetch_subs "$url" "$langs" 1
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
  local -a proxy_args=()
  [ -n "$_media_proxy" ] && proxy_args=(--proxy "$_media_proxy")
  yt-dlp \
    --js-runtimes node \
    --remote-components ejs:github \
    --socket-timeout 15 \
    --retries 3 \
    --sleep-requests "$_media_sleep_reqs" \
    "${proxy_args[@]}" \
    --skip-download \
    --list-subs \
    "$url"
}

yt-pl() {
  case "${1:-}" in
    -h|--help)
      _help_render "yt-pl" \
        "Скачивает плейлист (или диапазон) со встроенной обложкой, субтитрами в SRT и опциональной сборкой MKV." \
        "yt-pl [-h|--help] <URL> [высота] [items] [langs] [--mkv|--no-mkv]" \
        "  URL         Ссылка на плейлист
  высота      Потолок разрешения (по умолчанию: 1080)
  items       Диапазон/индексы yt-dlp (например: 1-5, 2,4,6-8, all)
  langs       Языки субтитров (например: es,ru или en,ru; sp -> es)
  --mkv       Собрать MKV с вшитыми SRT
  --no-mkv    Оставить MP4 + SRT без упаковки в MKV
  -h, --help  Показать эту справку" \
        "  yt-pl 'https://youtube.com/playlist?list=...' 720 1-5 en,ru
  yt-pl 'https://youtube.com/playlist?list=...' 480 1-3 es,ru --mkv"
      return 0
      ;;
  esac

  local url=""
  local height="1080"
  local items=""
  local langs=""
  local make_mkv=0

  local arg
  for arg in "$@"; do
    case "$arg" in
      --mkv) make_mkv=1 ;;
      --no-mkv) make_mkv=0 ;;
      http://*|https://*) url="$arg" ;;
      [0-9][0-9][0-9]|[0-9][0-9][0-9][0-9]) height="$arg" ;;
      all|[0-9]*-[0-9]*|[0-9]*,*|[0-9]*:[0-9]*) items="$arg" ;;
      *) [ -n "$url" ] && langs="$arg" ;;
    esac
  done

  [ -z "$url" ] && { echo "Укажи URL плейлиста (yt-pl -h для справки)" >&2; return 1; }

  mkdir -p "$_media_dir"
  _media_log "PL старт (${height}p, items=${items:-all}, subs=${langs:-none}, mkv=${make_mkv}): $url"

  local -a extra_args=(--yes-playlist -i --download-archive "$_media_dir/archive.txt")
  if [ -n "$items" ] && [ "$items" != "all" ]; then
    extra_args+=(--playlist-items "$items")
  fi
  if [ "$_media_thumb" = "1" ]; then
    extra_args+=(--embed-thumbnail --embed-metadata)
  fi

  if ! _yt_run \
    "${extra_args[@]}" \
    -f "$(_yt_fmt_height "$height")" \
    --merge-output-format mp4 \
    -o "$_yt_pl_tpl" \
    "$url"; then
    _media_log "WARN: ошибка загрузки части плейлиста, продолжаю"
  fi

  if [ -z "$langs" ] && [ "$make_mkv" -eq 0 ]; then
    return 0
  fi

  local -a ids=()
  mapfile -t ids < <(
    yt-dlp --flat-playlist --print id \
      ${items:+--playlist-items "$items"} \
      "$url" 2>/dev/null | sed '/^$/d'
  )

  local vid_id vid_url mp4_file thumb_file
  for vid_id in "${ids[@]}"; do
    vid_url="https://youtu.be/${vid_id}"
    if [ -n "$langs" ]; then
      _yt_fetch_subs "$vid_url" "$langs" 0
    fi

    if [ "$make_mkv" -eq 1 ]; then
      mp4_file="$(_yt_find_by_id "$vid_id" ".mp4")"
      [ -z "$mp4_file" ] && continue
      thumb_file="$(find "$_media_dir" -type f \( -name '*.webp' -o -name '*.jpg' -o -name '*.png' \) | grep -F "[${vid_id}]" | head -n 1)"
      _yt_assemble_mkv "$mp4_file" "$langs" "$thumb_file" "$vid_id" || true
    fi
  done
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
  выход       Итоговый файл (по умолчанию: <имя>.muxed.mkv)
  -h, --help  Показать эту справку" \
        "  vid-swap-audio video.mp4 audio.m4a"
      return 0
      ;;
  esac

  local video="${1:-}" audio="${2:-}"
  [ -f "$video" ] && [ -f "$audio" ] || { echo "Формат: vid-swap-audio <видео> <аудио> [выход]" >&2; return 1; }

  local base="${video%.*}"
  local out="${3:-${base}.muxed.mkv}"
  ffmpeg -hide_banner -loglevel error -i "$video" -i "$audio" -map 0:v -map 1:a -c:v copy -c:a copy "$out" && echo "Готово: $out"
}