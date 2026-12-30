#!/usr/bin/env bash
set -euo pipefail

# 使用 PURE 启用的 feeds。关闭的软件源也不能参与 Kconfig 扫描。
{
  cat feeds.conf.default
  printf '\n'
  cat "$GITHUB_WORKSPACE/feeds.conf.extra"
} | awk '
  FNR == NR {
    if (/^CONFIG_FEED_[[:alnum:]_]+[[:space:]]*=n[[:space:]]*$/) {
      feed = $0
      sub(/^CONFIG_FEED_/, "", feed)
      sub(/[[:space:]]*=n[[:space:]]*$/, "", feed)
      disabled[feed] = 1
    }
    next
  }
  $1 !~ /^src-/ || !($2 in disabled)
' "$GITHUB_WORKSPACE/upstream/Config/GENERAL_AX6600.txt" - > feeds.conf
./scripts/feeds update -a
./scripts/feeds install -a
./scripts/feeds install -f python3-pysocks python3-unidecode

# 只将 HONK 需要的官方包加入本地 feed，BTF 由同次 AX6600 构建生成。
honk_feed="$RUNNER_TEMP/ax6600-honk-feed"
mkdir -p "$honk_feed"
for package in honk honk-geodata luci-app-honk luci-lib-daeuniverse; do
  ln -sfn "$GITHUB_WORKSPACE/daeuniverse/$package" "$honk_feed/$package"
done
cp -R "$GITHUB_WORKSPACE/package/vmlinux-btf" package/

printf '\nsrc-link daeuniverse %s\n' "$honk_feed" >> feeds.conf
./scripts/feeds update daeuniverse
./scripts/feeds install -p daeuniverse honk honk-geodata luci-app-honk luci-lib-daeuniverse
