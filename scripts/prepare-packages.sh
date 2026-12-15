#!/usr/bin/env bash
set -euo pipefail

# 在 wrt/ 下运行。更新 feeds 前先补充软件源。
printf '\n' >> feeds.conf.default
cat "$GITHUB_WORKSPACE/feeds.conf.extra" >> feeds.conf.default
if [[ "$WRT_PROFILE" == PLUS ]]; then
  echo 'src-git passwall_packages https://github.com/Openwrt-Passwall/openwrt-passwall-packages' >> feeds.conf.default
fi
./scripts/feeds update -a

# 替换 feeds 中已有插件的源码可放在这里，安装时会建立对应链接。
./scripts/feeds install -a
./scripts/feeds install -f python3-pysocks python3-unidecode

# 安装 feeds 后加入外部插件，再统一由 .config 选择。
case "$WRT_PROFILE" in
  PLUS)
    (cd package && bash -e "$GITHUB_WORKSPACE/upstream/Scripts/Packages.sh")
    ;;
  HONK)
    # 只取 Honk 和 LuCI，避免引入其他内核的预制 BTF。
    cp -R "$GITHUB_WORKSPACE/daeuniverse"/{honk,luci-app-honk,luci-lib-daeuniverse} package/
    cp -R "$GITHUB_WORKSPACE/package/vmlinux-btf" package/
    ;;
  PURE) ;;
  *) echo "未知固件版本 $WRT_PROFILE" >&2; exit 1 ;;
esac
