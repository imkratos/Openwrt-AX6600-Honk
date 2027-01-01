#!/usr/bin/env bash
# 只有默认分支通过镜像校验后才能进入这里。并发由 publish job 串行化。
set -euo pipefail

api='repos/{owner}/{repo}'
run="${GITHUB_RUN_ID}-${GITHUB_RUN_ATTEMPT}"
pending="ax6600-pending-$run"
backup="ax6600-previous-$run"
title="AX6600 PURE + HONK $WRT_DATE"
latest_release() {
  gh api --paginate "$api/releases?per_page=100" --jq '.[] | select(.tag_name == "latest")'
}
latest_sha() {
  gh api "$api/git/matching-refs/tags/latest" --jq '.[] | select(.ref == "refs/tags/latest") | .object.sha'
}
old=$(latest_release)
old_sha=$(latest_sha)
if [[ -n $old || -n $old_sha ]]; then
  # 兼容上一版工作流生成的 latest。拒绝认领用户手工创建的 Release、草稿或孤立标签。
  if [[ -z $old_sha || -z $old ]] || ! jq -e '
      .author.login == "github-actions[bot]" and (.name | startswith("AX6600 PURE + HONK "))
      and (.draft == false) and (.immutable != true)' <<< "$old" >/dev/null; then
    echo '::error::latest 不是可替换的 AX6600 自动发布版本'
    exit 1
  fi
  old_id=$(jq -er .id <<< "$old")
fi

gh release create "$pending" --draft release/* --target "$GITHUB_SHA" \
  --title "$title" --notes "适用设备为京东云雅典娜 AX6600（RE-CS-02）。预装插件见附件中的 manifest。

固件源码提交：${SOURCE_COMMIT}
编译记录：${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY}/actions/runs/${GITHUB_RUN_ID}"
new_id=$(gh release view "$pending" --json databaseId,isDraft --jq 'select(.isDraft) | .databaseId')
[[ $new_id =~ ^[0-9]+$ && $new_id != "${old_id:-}" ]] || {
  echo '::error::未找到唯一的新草稿，保留当前版本'
  exit 1
}

move_tag() {
  gh api --silent --method PATCH "$api/git/refs/tags/latest" -f sha="$1" -F force=true
}

# 旧版保留全部附件和 Release ID。发布失败时，即使回滚请求也失败，仍有可下载的备份。
rollback() {
  local status=$? current
  trap - EXIT
  # 请求超时也可能是服务端已发布但响应丢失，此时不能把新固件的标签移回旧提交。
  if ! current=$(latest_release) ||
     { [[ -n $current ]] && [[ $(jq -er .id <<< "$current") != "$old_id" ]]; }; then
    echo "::error::无法确认 latest 仍属于旧版本，保留备份 $backup 供核对"
    exit "$status"
  fi
  echo "::error::切换 latest 失败，尝试恢复旧版 $backup"
  if move_tag "$old_sha" &&
     gh api --silent --method PATCH "$api/releases/$old_id" -f tag_name=latest -f make_latest=true; then
    gh api --silent --method DELETE "$api/git/refs/tags/$backup"
  else
    echo "::error::请检查旧 Release ID $old_id 和标签 $backup，原提交为 $old_sha"
  fi
  exit "$status"
}

if [[ -n $old_sha ]]; then
  # 创建独占的备份标签，若同名标签已存在则停止，不碰原来的 latest。
  gh api --silent --method POST "$api/git/refs" -f ref="refs/tags/$backup" -f sha="$old_sha"
  trap rollback EXIT
  gh api --silent --method PATCH "$api/releases/$old_id" -f tag_name="$backup"
  move_tag "$GITHUB_SHA"
fi
gh release edit "$pending" --tag latest --target "$GITHUB_SHA" --draft=false --latest
trap - EXIT

# 标签提交、发布 ID 和附件都必须与本次上传一致，核对失败时保留备份。
assets=$(for file in release/*; do
  jq -n --arg name "${file##*/}" --argjson size "$(wc -c < "$file")" '{name: $name, size: $size}'
done | jq -s 'sort_by(.name)')
if [[ $(latest_sha) != "$GITHUB_SHA" ]] ||
   ! gh api "$api/releases/tags/latest" | jq -e --arg id "$new_id" --arg title "$title" --argjson assets "$assets" \
       '(.id | tostring) == $id and .name == $title and .draft == false
        and (.assets | all(.[]; .state == "uploaded" and .size > 0))
        and (.assets | map({name, size}) | sort_by(.name)) == $assets' >/dev/null; then
  echo '::error::新版发布结果与预期不符，请核对 latest 和本次发布记录'
  exit 1
fi

# 只清理本次切换的旧版，不遍历删除其他发布及标签。
if [[ -n $old_sha ]]; then
  gh api --silent --method DELETE "$api/releases/$old_id"
  gh api --silent --method DELETE "$api/git/refs/tags/$backup"
fi
