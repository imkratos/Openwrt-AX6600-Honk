#!/usr/bin/env bash
set -euo pipefail
cd "${GITHUB_WORKSPACE:?}"
for repo in . upstream wrt daeuniverse daeuniverse/honk/src easytier zwrt; do
  commit=$(git -C "$repo" rev-parse HEAD)
  printf '%s %s\n' "$commit" "$repo"
done
# src-link 的源码仓库已在上方列出。只记录提交，不输出可能含凭据的软件源地址。
while read -r type name _; do
  case "$type" in
    src-git|src-git-full)
      test -e "wrt/feeds/$name/.git"
      commit=$(git -C "wrt/feeds/$name" rev-parse HEAD)
      printf '%s wrt/feeds/%s\n' "$commit" "$name"
      ;;
  esac
done < wrt/feeds.conf
