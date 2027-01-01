#!/usr/bin/env bash
set -euo pipefail
factory=${1:?factory image required}
workspace=${GITHUB_WORKSPACE:?}
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
offset=$((6 * 1024 * 1024))
fail() { echo "::error::$*" >&2; exit 1; }

[[ -s $workspace/wrt/.config ]] || fail '缺少最终编译配置'
[[ $(dd if="$factory" bs=1 skip="$offset" count=4 status=none) == hsqs ]] ||
  fail 'Factory 镜像的 SquashFS 偏移与 AX6600 分区布局不符'
unsquashfs -no-progress -no-xattrs -o "$offset" -d "$root/fs" "$factory" \
  etc/board.d etc/config etc/init.d etc/rc.d etc/rc.button etc/uci-defaults lib/wifi/mac80211.uc \
  sbin/fstrim usr/sbin/fstrim usr/sbin/https-dns-proxy usr/sbin/zmesh-agent lib/upgrade/keep.d/zmesh-agent

cd "$root/fs"
for service in fstrim https-dns-proxy; do
  if compgen -G "etc/rc.d/S[0-9][0-9]$service" >/dev/null; then
    fail "$service 不应默认开机启动"
  fi
done
if grep -Fxq 'CONFIG_PACKAGE_fstrim=y' "$workspace/wrt/.config"; then
  [[ -x usr/sbin/fstrim || -x sbin/fstrim ]] || fail '缺少 fstrim 程序'
  [[ -x etc/init.d/fstrim && -x etc/uci-defaults/98-default-fstrim ]] || fail '缺少 fstrim 手动或定时任务脚本'
elif [[ -e etc/init.d/fstrim || -e etc/uci-defaults/98-default-fstrim ]]; then
  fail '未选择 fstrim 但镜像仍有相关脚本'
fi
[[ ! -e etc/uci-defaults/99-default-wifi && ! -e etc/uci-defaults/97-default-https-dns-proxy ]] ||
  fail '仍包含旧版无线或 DoH 初始化脚本'
board=etc/board.d/04_ax6600_wifi
cmp "$board" "$workspace/wrt/package/base-files/files/$board" || fail '无线默认值未写入镜像'
grep -Fq 'wlan.defaults?.ssids' lib/wifi/mac80211.uc || fail '无线生成器已不支持板级 SSID'
if grep -Fxq 'CONFIG_PACKAGE_https-dns-proxy=y' "$workspace/wrt/.config"; then
  [[ -x usr/sbin/https-dns-proxy && -x etc/init.d/https-dns-proxy ]] || fail '缺少 DoH 程序或服务脚本'
  cmp etc/config/https-dns-proxy "$workspace/package/ax6600/https-dns-proxy" || fail 'DoH 默认配置不匹配'
elif [[ -e etc/config/https-dns-proxy ]]; then
  fail '未选择 DoH 但镜像仍有相关配置'
fi
if grep -Fxq 'CONFIG_PACKAGE_zmesh-agent=y' "$workspace/wrt/.config"; then
  [[ -x usr/sbin/zmesh-agent && -L etc/rc.d/S86zmesh-agent && -x etc/rc.d/S86zmesh-agent &&
     -x etc/rc.button/wps ]] || fail 'ZMesh 程序、启动项或按键缺失'
  grep -Fxq '/etc/zmesh-controller' lib/upgrade/keep.d/zmesh-agent || fail '缺少 ZMesh 配对信息升级保留规则'
  cmp etc/config/zmesh "$workspace/package/zmesh-agent/ax6600-zmesh.config" || fail 'ZMesh 默认配置不匹配'
  cmp etc/rc.button/wps "$workspace/package/zmesh-agent/ax6600-mesh-button" || fail 'MESH 按键处理程序不匹配'
elif [[ -e usr/sbin/zmesh-agent || -L etc/rc.d/S86zmesh-agent ]] ||
     cmp -s etc/rc.button/wps "$workspace/package/zmesh-agent/ax6600-mesh-button"; then
  fail '未选择 ZMesh 但镜像仍有程序、启动项或按键处理程序'
fi
