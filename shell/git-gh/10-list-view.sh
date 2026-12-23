#!/usr/bin/env bash

alias act='gh issue list -R activist-org/activist --state open --limit 50 --json number,title,labels,assignees,body,updatedAt --jq '\''[.[] | select(([.labels[].name] | any(. == "python" or . == "django" or . == "python:uv" or . == "backend" or . == "dev ops" or . == "blocked") | not)) | select((.title | test("^\\[Epic\\]"; "i")) | not)] | sort_by(.updatedAt) | reverse | .[] | ((.body // "") | gsub("\r\n"; "\n")) as $b | (if ($b | test("### Benefits")) then ["Benefits", ($b | sub("(?s)^.*?### Benefits\\s*"; "") | sub("(?s)\\n### .*$"; ""))] elif ($b | test("### Description")) then ["Description", ($b | sub("(?s)^.*?### Description\\s*"; "") | sub("(?s)\\n### .*$"; ""))] else ["Body", $b] end) as [$src, $txt] | "### #\(.number) — \(.title)\n**Labels:** \(([.labels[].name] | if length > 0 then join(", ") else "none" end))\n**Assignees:** \(([.assignees[].login] | if length > 0 then join(", ") else "none" end))\n\n**\($src):** \($txt | gsub("\n+"; " ") | .[0:260])...\n\n*Updated:* `\(.updatedAt)`\n\n---\n"'\'' | bat -l md -p'

_gh_issue_json_to_md() {
  jq -r '
    "# \(.title) (#\(.number))\n\n" +
    "- **State:** \(.state)\n" +
    "- **URL:** \(.url)\n" +
    "- **Author:** \(.author.login // "unknown")\n" +
    "- **Assignees:** \(([.assignees[]?.login] | if length > 0 then join(", ") else "none" end))\n" +
    "- **Labels:** \(([.labels[]?.name] | if length > 0 then join(", ") else "none" end))\n" +
    "- **Milestone:** \(.milestone.title // "none")\n" +
    "- **Created:** \(.createdAt)\n" +
    "- **Updated:** \(.updatedAt)\n" +
    (if .closedAt then "- **Closed:** \(.closedAt)\n" else "" end) +
    "\n## Description\n\n\(.body // "")\n" +
    (if (.comments | length) > 0 then
      "\n## Comments\n\n" + ([.comments[] | "### \(.author.login // "unknown") (\(.createdAt))\n\n\(.body)\n"] | join("\n---\n\n"))
    else "" end)
  '
}

iv() {
  case "${1:-}" in
    -h|--help)
      _help_render "iv" \
        "Скачивает issue по номеру через gh CLI и сохраняет в .issue/ в формате Markdown." \
        "iv [-h|--help] <номер> [owner/repo]" \
        "  номер        Номер issue в репозитории
  owner/repo   Необязательный репозиторий (по умолчанию — текущий через gh)
  -h, --help   Показать эту справку" \
        "  iv 42
  iv 15 owner/repo"
      return 0
      ;;
  esac

  local num="${1:?Укажи номер issue: iv <номер> [owner/repo]}"
  local repo="${2:-}"
  local repo_flag=()
  [[ -n "$repo" ]] && repo_flag=(-R "$repo")

  mkdir -p .issue || return 1

  local safe_repo="${repo//\//-}"
  local out_file
  if [[ -n "$safe_repo" ]]; then
    out_file=".issue/issue-${safe_repo}-${num}.md"
  else
    out_file=".issue/issue-${num}.md"
  fi

  gh issue view "$num" "${repo_flag[@]}" --json number,title,state,url,author,assignees,labels,milestone,createdAt,updatedAt,closedAt,body,comments \
    | _gh_issue_json_to_md > "$out_file" && echo "Issue #${num} сохранено в ${out_file}"
}

p2() {
  local proj_num="2"
  local status_filter=""
  local prio_filter=""

  if [[ $# -gt 0 && "$1" =~ ^[0-9]+$ ]]; then
    proj_num="$1"
    shift
  fi

  while [[ $# -gt 0 ]]; do
    case "$1" in
      -h|--help)
        _help_render "p2" \
          "Красивый вывод карточек GitHub Project (по умолчанию проект 2) со статусом, приоритетом и заметками." \
          "p2 [номер_проекта] [-s|--status статус] [-p|--prio приоритет]" \
          "  номер_проекта       Номер проекта (по умолчанию: 2)
  -s, --status <val>  Фильтр по статусу
  -p, --prio <val>    Фильтр по приоритету
  -h, --help          Показать справку" \
          "  p2
  p2 2 -p High
  p2 3 -s \"In Progress\""
        return 0
        ;;
      -s|--status)
        status_filter="${2:?Укажи статус для $1}"
        shift 2
        ;;
      -p|--prio)
        prio_filter="${2:?Укажи приоритет для $1}"
        shift 2
        ;;
      *)
        echo "Неизвестный аргумент: $1" >&2
        return 1
        ;;
    esac
  done

  local jq_expr
  jq_expr=$(cat <<EOF
.items[]
| {
    num: (.content.number // "-"),
    status: (.status // .Status // "-"),
    prio: (.priority // .Priority // "-"),
    title: (.title // "-"),
    notes: ((.notes // .Notes // "") | gsub("[\\r\\n]+"; " ") | if length > 60 then .[:57] + "..." else . end)
  }
| select(
    ("${status_filter}" == "" or (.status | ascii_downcase) == ("${status_filter}" | ascii_downcase))
    and ("${prio_filter}" == "" or (.prio | ascii_downcase) == ("${prio_filter}" | ascii_downcase))
  )
| [
    ("#" + (.num | tostring)),
    ("[" + .status + "]"),
    ("P:" + .prio),
    .title,
    (if .notes != "" then "— " + .notes else "" end)
  ]
| @tsv
EOF
)

  if command -v column >/dev/null 2>&1; then
    gh project item-list "$proj_num" --owner "@me" -L 100 --format json --jq "$jq_expr" | column -t -s $'\t'
  else
    gh project item-list "$proj_num" --owner "@me" -L 100 --format json --jq "$jq_expr"
  fi
}

