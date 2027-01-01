#!/usr/bin/env bash
# 使用独立的 gh 替身，所有分支都只能读写临时目录。
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
mkdir release
printf 'data' > release/firmware.bin
cat > gh <<'MOCK'
#!/usr/bin/env bash
set -eu
echo "$*" >> calls
case "$*" in
  'api --paginate '*|'api repos/{owner}/{repo}/releases/tags/latest')
    cat latest ;;
  'api repos/{owner}/{repo}/git/matching-refs/tags/latest '*)
    cat sha ;;
  'release create ax6600-pending-12-1 '*)
    [[ $scenario != upload ]] ;;
  'release view ax6600-pending-12-1 '*)
    echo 8 ;;
  'api --silent --method POST repos/{owner}/{repo}/git/refs '*)
    cp latest backup ;;
  'api --silent --method PATCH repos/{owner}/{repo}/releases/7 -f tag_name=ax6600-previous-12-1')
    : > latest ;;
  'api --silent --method PATCH repos/{owner}/{repo}/git/refs/tags/latest '*)
    echo "${7#sha=}" > sha ;;
  'release edit ax6600-pending-12-1 '*)
    [[ $scenario != fail ]] || exit 23
    echo '{"id":8,"draft":false,"name":"AX6600 PURE + HONK test","assets":[{"name":"firmware.bin","size":4,"state":"uploaded"}]}' > latest
    if [[ $scenario == initial ]]; then echo new > sha; fi
    if [[ $scenario == wrong_tag ]]; then echo stale > sha; fi
    if [[ $scenario == incomplete ]]; then jq '.assets = []' latest > changed; mv changed latest; fi
    [[ $scenario != timeout ]] ;;
  'api --silent --method PATCH repos/{owner}/{repo}/releases/7 -f tag_name=latest '*)
    cp backup latest ;;
  'api --silent --method DELETE repos/{owner}/{repo}/releases/7')
    touch removed ;;
  'api --silent --method DELETE repos/{owner}/{repo}/git/refs/tags/ax6600-previous-12-1')
    rm backup ;;
  *) echo "Unexpected gh call: $*" >&2; exit 99 ;;
esac
MOCK
chmod +x gh
export PATH="$tmp:$PATH" GH_TOKEN=mock GITHUB_SHA=new WRT_DATE=test SOURCE_COMMIT=src
export GITHUB_SERVER_URL=https://example.invalid GITHUB_REPOSITORY=test/repo GITHUB_RUN_ID=12 GITHUB_RUN_ATTEMPT=1
for scenario in initial upgrade upload fail timeout manual wrong_tag incomplete; do
  export scenario
  mkdir "$scenario"
  cd "$scenario"
  ln -s ../release release
  echo '{"id":7,"name":"AX6600 PURE + HONK old","draft":false,"author":{"login":"github-actions[bot]"}}' > latest
  echo old > sha
  if [[ $scenario == initial ]]; then : > latest; : > sha; fi
  if [[ $scenario == manual ]]; then echo '{"id":7,"name":"manual"}' > latest; fi
  rc=0
  bash "$repo/scripts/publish.sh" >log 2>&1 || rc=$?
  case "$scenario" in
    initial|upgrade)
      [[ $rc == 0 && $(jq .id latest) == 8 && $(cat sha) == new && ! -f backup ]]
      [[ $scenario == initial || -f removed ]] ;;
    timeout)
      [[ $rc != 0 && $(jq .id latest) == 8 && $(cat sha) == new && -s backup && ! -f removed ]] ;;
    wrong_tag|incomplete)
      [[ $rc != 0 && $(jq .id latest) == 8 && -s backup && ! -f removed ]]
      grep -q '新版发布结果与预期不符' log ;;
    upload|fail|manual)
      [[ $rc != 0 && $(jq .id latest) == 7 && $(cat sha) == old && ! -f removed ]]
      if [[ $scenario == fail ]]; then [[ $rc == 23 && ! -f backup ]]; fi
      if [[ $scenario == manual ]] && grep -q 'release create' calls; then exit 1; fi ;;
  esac
  echo "[PASS] publish: $scenario"
  cd ..
done
