#!/usr/bin/env bash

_gh_parts_dir="${XDG_CONFIG_HOME:-$HOME/.config}/shell/git-gh"

if [[ -d "$_gh_parts_dir" ]]; then
  for _gh_part in "$_gh_parts_dir"/*.sh; do
    [[ -r "$_gh_part" ]] && . "$_gh_part"
  done
  unset _gh_part
fi
unset _gh_parts_dir

