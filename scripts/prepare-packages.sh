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

# EasyTier 的两个包共享仓库根目录的 version.mk。
easytier_feed="$GITHUB_WORKSPACE/easytier"
patch --batch --forward -d "$easytier_feed" -p1 < "$GITHUB_WORKSPACE/patches/easytier-build.patch"
chmod +x "$easytier_feed/luci-app-easytier/root/etc/init.d/easytier"
easytier_keep_dir="$easytier_feed/luci-app-easytier/root/lib/upgrade/keep.d"
mkdir -p "$easytier_keep_dir"
printf '%s\n' /etc/easytier/ > "$easytier_keep_dir/easytier"
printf '\nsrc-link easytier %s\n' "$easytier_feed" >> feeds.conf
./scripts/feeds update easytier
./scripts/feeds install -p easytier luci-app-easytier easytier-noweb

# AX6600 通过实体 MESH 键开启 ZMesh 有线配对。
zmesh_feed="$GITHUB_WORKSPACE/zwrt/package/fxfall/zmesh-agent"
patch --batch --forward -d "$zmesh_feed" -p1 < "$GITHUB_WORKSPACE/patches/zmesh-agent-wired.patch"
cp "$GITHUB_WORKSPACE/package/zmesh-agent/ax6600-mesh-button" \
  "$GITHUB_WORKSPACE/package/zmesh-agent/ax6600-zmesh.config" "$zmesh_feed/zmesh-agent/files/"
printf '\nsrc-link zmesh %s\n' "$zmesh_feed" >> feeds.conf
./scripts/feeds update zmesh
./scripts/feeds install -p zmesh zmesh-agent

# 用 LuCI 的 UCI 开关关闭全新安装的 Tailscale，旧配置缺少该选项时沿用原行为。
patch --batch --forward -d feeds/packages/net/tailscale -p1 < "$GITHUB_WORKSPACE/patches/tailscale-default-disabled.patch"
