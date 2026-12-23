#!/usr/bin/env bash

_iupdate_collect_csv() {
  local raw="$1"
  local target_name="$2"
  local IFS=','
  local parts=()
  local item trimmed

  read -r -a parts <<< "$raw"
  for item in "${parts[@]}"; do
    trimmed="${item#"${item%%[![:space:]]*}"}"
    trimmed="${trimmed%"${trimmed##*[![:space:]]}"}"
    [[ -n "$trimmed" ]] && eval "${target_name}+=(\"\$trimmed\")"
  done
}

iupdate() {
  local limit=""
  local state="${GH_ISSUE_UPDATE_STATE:-all}"
  local sort_by="${GH_ISSUE_UPDATE_SORT:-created}"
  local sort_dir="desc"
  local sub_dir="${GH_ISSUE_UPDATE_DIR:-update}"
  local clean_dir=1
  local use_upstream=1
  local open_dir="${GH_ISSUE_UPDATE_OPEN:-1}"
  local explicit_repo=""

  local assignee_filter=""
  local unassigned_only=0
  local assigned_only=0
  local include_labels=()
  local exclude_labels=()
  local exclude_epics=0

  while [[ $# -gt 0 ]]; do
    case "$1" in
      -h|--help)
        _help_render "iupdate" \
          "Выгружает <n> issue с фильтрами по assignee/labels, выбором репозитория и сортировкой в .issue/<dir>/." \
          "iupdate [-h|--help] [-s|--state open|closed|all] [-o|--open] [--sort created|updated|number|comments] [--asc] [-d|--dir имя] [--no-clean] [--no-upstream] [--no-open] [-R owner/repo] [--unassigned|--assigned|--assignee <login>] [--label <имя[,имя2,...]>] [--exclude-label <имя[,имя2,...]>] [--no-epics] <n>" \
          "  n                        Положительное целое число — сколько issue сохранить
  -s, --state <состояние>  open, closed или all (по умолчанию: \$GH_ISSUE_UPDATE_STATE или all)
  -o, --open               Сокращение для --state open
  --sort <поле>            created, updated, number или comments (по умолчанию: \$GH_ISSUE_UPDATE_SORT или created)
  --asc                    Сортировать по возрастанию (по умолчанию — по убыванию)
  -d, --dir <имя>          Подкаталог внутри .issue (по умолчанию: \$GH_ISSUE_UPDATE_DIR или update)
  --no-clean               Не очищать целевой каталог перед сохранением
  --no-upstream            Не брать issue из родительского репозитория форка
  --no-open                Не переходить в целевой каталог после выгрузки (по умолчанию: \$GH_ISSUE_UPDATE_OPEN или 1)
  -R, --repo <owner/repo>  Явно указать репозиторий
  --unassigned             Только issue без исполнителя
  --assigned               Только issue с назначенным исполнителем
  --assignee <login>       Только issue, назначенные на <login>
  --label <имя[,имя2,...]> Оставить issue хотя бы с одной из указанных меток (через запятую или повтор флага)
  --exclude-label <имя[,...]> Исключить issue с указанными метками (через запятую или повтор флага)
  --no-epics               Исключить issue с заголовком вида [Epic]
  -h, --help               Показать эту справку" \
          "  iupdate --open --unassigned --label vue,typescript,frontend 10
  iupdate --open --label \"vue, typescript\" --exclude-label \"blocked, wontfix\" 15
  iupdate --no-open -R owner/repo --sort updated 10"
        return 0
        ;;
      -s|--state)
        state="${2:?Укажи значение для $1: open, closed или all}"
        shift 2
        ;;
      -o|--open)
        state="open"
        shift
        ;;
      --sort)
        sort_by="${2:?Укажи поле сортировки для $1: created, updated, number или comments}"
        shift 2
        ;;
      --asc)
        sort_dir="asc"
        shift
        ;;
      -d|--dir)
        sub_dir="${2:?Укажи имя подпапки в .issue для $1}"
        shift 2
        ;;
      --no-clean)
        clean_dir=0
        shift
        ;;
      --no-upstream)
        use_upstream=0
        shift
        ;;
      --no-open)
        open_dir=0
        shift
        ;;
      -R|--repo)
        explicit_repo="${2:?Укажи репозиторий в формате owner/repo для $1}"
        shift 2
        ;;
      --unassigned)
        unassigned_only=1
        shift
        ;;
      --assigned)
        assigned_only=1
        shift
        ;;
      --assignee)
        assignee_filter="${2:?Укажи логин для $1}"
        shift 2
        ;;
      --label)
        _iupdate_collect_csv "${2:?Укажи имя метки или список через запятую для $1}" include_labels
        shift 2
        ;;
      --exclude-label)
        _iupdate_collect_csv "${2:?Укажи имя метки или список через запятую для $1}" exclude_labels
        shift 2
        ;;
      --no-epics)
        exclude_epics=1
        shift
        ;;
      -*)
        echo "Неизвестный флаг: $1" >&2
        return 1
        ;;
      *)
        if [[ -z "$limit" ]]; then
          limit="$1"
        else
          echo "Лишний аргумент: $1" >&2
          return 1
        fi
        shift
        ;;
    esac
  done

  if [[ -z "$limit" ]] || ! [[ "$limit" =~ ^[1-9][0-9]*$ ]]; then
    echo "Ошибка: укажи положительное целое число n. Пример: iupdate 10" >&2
    return 1
  fi

  case "$sort_by" in
    created|updated|number|comments) ;;
    *)
      echo "Ошибка: --sort поддерживает только created, updated, number или comments" >&2
      return 1
      ;;
  esac

  local root_dir
  root_dir="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
  local target_dir="${root_dir}/.issue/${sub_dir}"

  local target_repo="" repo_flag=()
  if [[ -n "$explicit_repo" ]]; then
    target_repo="$explicit_repo"
  elif [[ "$use_upstream" -eq 1 ]]; then
    target_repo="$(gh repo view --json isFork,parent --jq 'if .isFork and .parent != null then (.parent.owner.login + "/" + .parent.name) else empty end' 2>/dev/null || true)"
  fi

  if [[ -n "$target_repo" ]]; then
    repo_flag=(-R "$target_repo")
  fi

  if [[ "$clean_dir" -eq 1 ]]; then
    rm -rf -- "$target_dir"
  fi
  mkdir -p -- "$target_dir" || return 1

  local fetch_limit=100
  if [[ "$limit" -gt 100 ]]; then
    fetch_limit="$limit"
  fi

  local jq_inc_json="[]" jq_exc_json="[]"
  if (( ${#include_labels[@]} > 0 )); then
    jq_inc_json="$(printf '%s\n' "${include_labels[@]}" | jq -R . | jq -s .)"
  fi
  if (( ${#exclude_labels[@]} > 0 )); then
    jq_exc_json="$(printf '%s\n' "${exclude_labels[@]}" | jq -R . | jq -s .)"
  fi

  local jq_sort_expr
  case "$sort_by" in
    created)  jq_sort_expr='sort_by(.createdAt)' ;;
    updated)  jq_sort_expr='sort_by(.updatedAt)' ;;
    number)   jq_sort_expr='sort_by(.number)' ;;
    comments) jq_sort_expr='sort_by(.comments | length)' ;;
  esac
  [[ "$sort_dir" == "desc" ]] && jq_sort_expr="${jq_sort_expr} | reverse"

  local jq_filter
  jq_filter=$(cat <<EOF
[
  .[]
  | ([.labels[].name]) as \$lbls
  | ([.assignees[].login]) as \$asgns
  | select(
      (if ${unassigned_only} == 1 then (\$asgns | length == 0) else true end)
      and (if ${assigned_only} == 1 then (\$asgns | length > 0) else true end)
      and (if "${assignee_filter}" != "" then (\$asgns | any(. == "${assignee_filter}")) else true end)
      and ((${jq_inc_json} | length) == 0 or (\$lbls | any(. as \$x | (${jq_inc_json} | index(\$x) != null))))
      and ((${jq_exc_json} | length) == 0 or ((\$lbls | any(. as \$x | (${jq_exc_json} | index(\$x) != null))) | not))
      and (if ${exclude_epics} == 1 then ((.title // "") | test("^\\\\[Epic\\\\]"; "i") | not) else true end)
    )
]
| ${jq_sort_expr}
| .[:${limit}]
| .[].number
EOF
)

  local numbers
  if ! numbers="$(gh issue list "${repo_flag[@]}" --state "$state" --limit "$fetch_limit" --json number,title,createdAt,updatedAt,labels,assignees,comments --jq "$jq_filter")"; then
    echo "Ошибка при получении списка issue через gh${target_repo:+ (${target_repo})}" >&2
    return 1
  fi

  if [[ -z "$numbers" ]]; then
    echo "Issue не найдены (state=${state}${target_repo:+, repo=${target_repo}}). Каталог: ${target_dir}"
    return 0
  fi

  local width="${#limit}"
  [[ "$width" -ge 2 ]] || width=2

  local num json_data created_at title date_str safe_title rank_prefix out_file count=0
  local _y _m _d

  while IFS= read -r num; do
    [[ -n "$num" ]] || continue

    json_data="$(gh issue view "$num" "${repo_flag[@]}" --json number,title,state,url,author,assignees,labels,milestone,createdAt,updatedAt,closedAt,body,comments)" || continue

    created_at="$(printf '%s\n' "$json_data" | jq -r '.createdAt // empty')"
    title="$(printf '%s\n' "$json_data" | jq -r 'if (.title // "") == "" then "issue-\(.number)" else .title end')"

    if [[ "$created_at" =~ ^([0-9]{4})-([0-9]{2})-([0-9]{2}) ]]; then
      _y="${BASH_REMATCH[1]}"
      _m="$((10#${BASH_REMATCH[2]}))"
      _d="$((10#${BASH_REMATCH[3]}))"
      date_str="${_d}.${_m}.${_y}"
    else
      date_str="0.0.0"
    fi

    safe_title="$(printf '%s' "$title" | command tr '/\\:*?"<>|' '_' | sed -E 's/[[:space:]]+/ /g; s/^[[:space:]]+//; s/[[:space:]]+$//')"
    [[ -n "$safe_title" ]] || safe_title="issue-${num}"

    ((count++))
    printf -v rank_prefix "%0${width}d_" "$count"
    out_file="${target_dir}/${rank_prefix}${date_str} #${num} ${safe_title}.md"

    printf '%s\n' "$json_data" | _gh_issue_json_to_md > "$out_file"
  done <<< "$numbers"

  echo "Сохранено issue: ${count} (state=${state}, sort=${sort_by} ${sort_dir}${target_repo:+, repo=${target_repo}}) -> ${target_dir}"

  if (( open_dir == 1 && count > 0 )); then
    cd -- "$target_dir" || return 1
    if declare -F tr >/dev/null 2>&1; then
      tr 1
    elif command -v tree >/dev/null 2>&1; then
      tree -C -a -L 1
    else
      ls -la
    fi
  fi
}

pupdate() {
  local proj_num=""
  local owner="${GH_PROJECT_OWNER:-@me}"
  local sort_dir="desc"
  local limit="${GH_PROJECT_UPDATE_LIMIT:-10}"
  local no_limit=0
  local clean_dir=1
  local open_dir="${GH_PROJECT_UPDATE_OPEN:-1}"
  local -a field_filters=()

  while [[ $# -gt 0 ]]; do
    case "$1" in
      -h|--help)
        _help_render "pupdate" \
          "Выгружает элементы GitHub Project в ~/.projects/<owner>/<номер> со всеми полями проекта, списком полей issue/PR и фильтрацией по --field." \
          "pupdate [-h|--help] [-o|--owner владелец] [-f|--field поле=значение]... [--asc] [-n|--limit n] [--no-limit] [--no-clean] [--no-open] <номер_проекта>" \
          "  номер_проекта         Положительное целое число — номер проекта
  -o, --owner <owner>   Владелец проекта (по умолчанию: \$GH_PROJECT_OWNER или @me)
  -f, --field <k=v>     Фильтр по полю (можно повторять: разные поля = И, одно поле = ИЛИ)
  --asc                 Сортировать по возрастанию номера issue/PR (по умолчанию — по убыванию)
  -n, --limit <n>       Ограничить число элементов (по умолчанию: \$GH_PROJECT_UPDATE_LIMIT или 10)
  --no-limit            Скачать все подходящие элементы без ограничения лимитом
  --no-clean            Не очищать целевой каталог перед сохранением
  --no-open             Не переходить в целевой каталог после выгрузки (по умолчанию: \$GH_PROJECT_UPDATE_OPEN или 1)
  -h, --help            Показать эту справку" \
          "  pupdate 2
  pupdate 1 -o activist-org -f status=\"In Progress\" -n 5
  pupdate 1 -o activist-org --no-limit"
        return 0
        ;;
      -o|--owner)
        owner="${2:?Укажи владельца проекта для $1}"
        shift 2
        ;;
      -f|--field)
        if [[ -z "${2:-}" || "$2" != *=* ]]; then
          echo "Ошибка: $1 ожидает формат имя_поля=значение (получено: '${2:-}')" >&2
          return 1
        fi
        field_filters+=("$2")
        shift 2
        ;;
      --asc)
        sort_dir="asc"
        shift
        ;;
      -n|--limit)
        limit="${2:?Укажи положительное целое число для $1}"
        no_limit=0
        shift 2
        ;;
      --no-limit)
        no_limit=1
        limit=0
        shift
        ;;
      --no-clean)
        clean_dir=0
        shift
        ;;
      --no-open)
        open_dir=0
        shift
        ;;
      -*)
        echo "Неизвестный флаг: $1" >&2
        return 1
        ;;
      *)
        if [[ -z "$proj_num" ]]; then
          proj_num="$1"
        else
          echo "Лишний аргумент: $1" >&2
          return 1
        fi
        shift
        ;;
    esac
  done

  if [[ -z "$proj_num" ]] || ! [[ "$proj_num" =~ ^[1-9][0-9]*$ ]]; then
    echo "Ошибка: укажи положительное целое число — номер проекта. Пример: pupdate 2" >&2
    return 1
  fi

  if [[ "$no_limit" -eq 0 ]] && ! [[ "$limit" =~ ^[1-9][0-9]*$ ]]; then
    echo "Ошибка: --limit должен быть положительным целым числом" >&2
    return 1
  fi

  local effective_limit=0
  [[ "$no_limit" -eq 0 ]] && effective_limit="$limit"

  local filters_json="{}"
  if [[ "${#field_filters[@]}" -gt 0 ]]; then
    local item k v
    for item in "${field_filters[@]}"; do
      k="${item%%=*}"
      v="${item#*=}"
      k="$(printf '%s' "$k" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//' | tr '[:upper:]' '[:lower:]')"
      v="$(printf '%s' "$v" | sed -E 's/[[:space:]]+/ /g; s/^ //; s/ $//' | tr '[:upper:]' '[:lower:]')"
      filters_json="$(printf '%s\n' "$filters_json" | jq --arg k "$k" --arg v "$v" '.[$k] = ((.[$k] // []) + [$v])')"
    done
  fi

  local safe_owner
  safe_owner="$(printf '%s' "$owner" | command tr '/\\:*?"<>| ' '_')"
  [[ -n "$safe_owner" ]] || safe_owner="me"

  local target_dir="${HOME}/.projects/${safe_owner}/${proj_num}"

  if [[ "$clean_dir" -eq 1 ]]; then
    rm -rf -- "$target_dir"
  fi
  mkdir -p -- "$target_dir" || return 1

  local raw_items_json
  if ! raw_items_json="$(
    gh project item-list "$proj_num" --owner "$owner" -L 500 --format json --jq '[.items[]]'
  )"; then
    echo "Ошибка при получении элементов проекта #${proj_num} (owner=${owner})" >&2
    return 1
  fi

  local asc_flag="false"
  [[ "$sort_dir" == "asc" ]] && asc_flag="true"

  local items_json
  if [[ "${#field_filters[@]}" -gt 0 ]]; then
    if ! items_json="$(
      printf '%s\n' "$raw_items_json" | jq \
        --argjson filters "$filters_json" \
        --argjson limit "$effective_limit" \
        --argjson asc "$asc_flag" '
        def norm_str($s):
          ($s | tostring | gsub("\\s+"; " ") | sub("^ "; "") | sub(" $"; "") | ascii_downcase);

        def get_field($k):
          ($k | split(".")) as $parts
          | reduce $parts[] as $p (
              .;
              if . == null then null
              elif type == "object" then
                ([to_entries[] | select((.key | ascii_downcase) == ($p | ascii_downcase)) | .value] | .[0] // null)
              else null
              end
            );

        def leaf_vals($v):
          if $v == null then []
          elif type == "array" then ([ $v[] | leaf_vals(.) ] | add // [])
          elif type == "object" then ([ $v[] | leaf_vals(.) ] | add // [])
          else [ norm_str($v) ]
          end;

        def match_all($f):
          ($f | to_entries) as $entries
          | all($entries[];
              .key as $k
              | .value as $want
              | (leaf_vals(get_field($k))) as $have
              | ($want | any(. as $w | ($have | index($w) != null)))
            );

        [ .[] | select(match_all($filters)) ]
        | sort_by(.content.number // 0)
        | if $asc then . else reverse end
        | if $limit > 0 then .[:$limit] else . end
      '
    )"; then
      echo "Ошибка при фильтрации/сортировке элементов проекта #${proj_num}" >&2
      return 1
    fi
  else
    if ! items_json="$(
      printf '%s\n' "$raw_items_json" | jq \
        --argjson limit "$effective_limit" \
        --argjson asc "$asc_flag" '
        sort_by(.content.number // 0)
        | if $asc then . else reverse end
        | if $limit > 0 then .[:$limit] else . end
      '
    )"; then
      echo "Ошибка при сортировке элементов проекта #${proj_num}" >&2
      return 1
    fi
  fi

  local total
  total="$(printf '%s\n' "$items_json" | jq 'length')"

  if [[ -z "$total" || "$total" -eq 0 ]]; then
    echo "Элементы в проекте #${proj_num} (owner=${owner}) по заданным условиям не найдены. Каталог: ${target_dir}"
    return 0
  fi

  local jq_render_tree
  jq_render_tree='
    def fmt_scalar($s):
      if $s == null then "`null`"
      elif ($s | type) == "string" and $s == "" then "`\"\"`"
      else ($s | tostring | gsub("\r\n"; "\n") | gsub("\n"; " "))
      end;

    def render_val($indent; $v):
      if ($v | type) == "object" then
        (
          $v | to_entries[]
          | ($indent + "- **" + .key + ":**" + (
              if ((.value | type) == "object" or (.value | type) == "array") and ((.value | length) > 0) then
                "\n" + render_val($indent + "  "; .value)
              elif (.value | type) == "array" then
                " []"
              elif (.value | type) == "object" then
                " {}"
              else
                " " + fmt_scalar(.value)
              end
            ))
        )
      elif ($v | type) == "array" then
        (
          if ($v | length) == 0 then
            $indent + "- *(пусто)*"
          else
            foreach $v[] as $item (
              -1;
              $item;
              ($indent + "- " + (
                if (($item | type) == "object" or ($item | type) == "array") and (($item | length) > 0) then
                  "\n" + render_val($indent + "  "; $item)
                elif ($item | type) == "array" then
                  "[]"
                elif ($item | type) == "object" then
                  "{}"
                else
                  fmt_scalar($item)
                end
              ))
            )
          end
        )
      else
        $indent + fmt_scalar($v)
      end;
  '

  local width="${#total}"
  [[ "$width" -ge 2 ]] || width=2

  local count=0 idx=0 created_at title num repo
  local issue_json issue_fields_md body_md comments_md proj_fields_md
  local date_prefix safe_title rank_prefix out_file _y _m _d

  while [[ "$idx" -lt "$total" ]]; do
    title="$(printf '%s\n' "$items_json" | jq -r --argjson idx "$idx" '.[$idx].title // ("item-" + (($idx + 1) | tostring))')"
    num="$(printf '%s\n' "$items_json" | jq -r --argjson idx "$idx" '.[$idx].content.number // empty')"
    repo="$(printf '%s\n' "$items_json" | jq -r --argjson idx "$idx" '.[$idx].repository // empty')"

    proj_fields_md="$(
      printf '%s\n' "$items_json" | jq -r --argjson idx "$idx" "${jq_render_tree}
        .[$idx] | render_val(\"\"; .)
      "
    )"

    created_at=""
    date_prefix=""
    issue_json=""
    issue_fields_md=""
    body_md=""
    comments_md=""

    if [[ -n "$num" && -n "$repo" ]]; then
      issue_json="$(gh issue view "$num" -R "$repo" --json number,title,state,url,author,assignees,labels,milestone,createdAt,updatedAt,closedAt,body,comments 2>/dev/null || true)"
      if [[ -z "$issue_json" ]]; then
        issue_json="$(gh pr view "$num" -R "$repo" --json number,title,state,url,author,assignees,labels,milestone,createdAt,updatedAt,closedAt,body,comments 2>/dev/null || true)"
      fi

      if [[ -n "$issue_json" ]]; then
        created_at="$(printf '%s\n' "$issue_json" | jq -r '.createdAt // empty')"
        if [[ "$created_at" =~ ^([0-9]{4})-([0-9]{2})-([0-9]{2}) ]]; then
          _y="${BASH_REMATCH[1]}"
          _m="$((10#${BASH_REMATCH[2]}))"
          _d="$((10#${BASH_REMATCH[3]}))"
          date_prefix="${_d}.${_m}.${_y} "
        fi

        issue_fields_md="$(
          printf '%s\n' "$issue_json" | jq -r '
            def clean_line($s):
              if $s == null or $s == "" then "-"
              else ($s | tostring | gsub("\r\n"; "\n") | gsub("\n"; " "))
              end;

            [
              "- **Number:** #" + ((.number // "-") | tostring),
              "- **Title:** " + clean_line(.title),
              "- **State:** " + clean_line(.state),
              "- **URL:** " + clean_line(.url),
              "- **Author:** " + (if .author.login then "@" + .author.login else "-" end),
              "- **Assignees:** " + (
                if ((.assignees // []) | length) == 0 then "-"
                else ([.assignees[].login // empty | "@" + .] | join(", "))
                end
              ),
              "- **Labels:** " + (
                if ((.labels // []) | length) == 0 then "-"
                else ([.labels[].name // empty | "`" + . + "`"] | join(", "))
                end
              ),
              "- **Milestone:** " + (
                if .milestone == null then "-"
                else clean_line(.milestone.title) +
                     (if ((.milestone.dueOn // "") != "") then " (due: " + clean_line(.milestone.dueOn) + ")" else "" end)
                end
              ),
              "- **Milestone description:** " + (
                if .milestone == null then "-"
                else clean_line(.milestone.description)
                end
              ),
              "- **Created:** " + clean_line(.createdAt),
              "- **Updated:** " + clean_line(.updatedAt),
              "- **Closed:** " + clean_line(.closedAt)
            ] | join("\n")
          '
        )"

        body_md="$(printf '%s\n' "$issue_json" | jq -r '(.body // "") | gsub("\r\n"; "\n") | gsub("^\\s+|\\s+$"; "")')"

        comments_md="$(
          printf '%s\n' "$issue_json" | jq -r '
            (.comments // [])
            | map(
                "### @" + (.author.login // "unknown") + " (" + (.createdAt // "") + ")\n\n" +
                ((.body // "") | gsub("\r\n"; "\n") | gsub("^\\s+|\\s+$"; ""))
              )
            | join("\n\n")
          '
        )"
      fi
    fi

    safe_title="$(printf '%s' "$title" | command tr '/\\:*?"<>|' '_' | sed -E 's/[[:space:]]+/ /g; s/^[[:space:]]+//; s/[[:space:]]+$//')"
    [[ -n "$safe_title" ]] || safe_title="item-$((idx + 1))"

    ((count++))
    printf -v rank_prefix "%0${width}d_" "$count"

    if [[ -n "$num" ]]; then
      out_file="${target_dir}/${rank_prefix}${date_prefix}#${num} ${safe_title}.md"
    else
      out_file="${target_dir}/${rank_prefix}${date_prefix}${safe_title}.md"
    fi

    {
      echo "# ${title}"
      echo ""
      echo "## Project Fields"
      echo ""
      printf '%s\n' "$proj_fields_md"

      if [[ -n "$issue_fields_md" ]]; then
        echo ""
        echo "## Issue / PR Fields"
        echo ""
        printf '%s\n' "$issue_fields_md"
      fi

      if [[ -n "$body_md" ]]; then
        echo ""
        echo "## Body"
        echo ""
        printf '%s\n' "$body_md"
      fi

      if [[ -n "$comments_md" ]]; then
        echo ""
        echo "## Comments"
        echo ""
        printf '%s\n' "$comments_md"
      fi
    } > "$out_file"

    ((idx++))
  done

  echo "Сохранено элементов: ${count} (project=#${proj_num}, owner=${owner}, order=${sort_dir}) -> ${target_dir}"

  if (( open_dir == 1 && count > 0 )); then
    cd -- "$target_dir" || return 1
    printf '%s\n' "$target_dir"/*
  fi
}

