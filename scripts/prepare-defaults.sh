#!/usr/bin/env bash
# 在 Settings.sh 和 defconfig 之后运行。所有路径都属于本次编译的源码树。
set -euo pipefail

base=package/base-files/files/etc
wifi=package/network/config/wifi-scripts/files/lib/wifi/mac80211.uc
grep -Fq 'wlan.defaults?.ssids' "$wifi"
grep -Fq 'wlan.defaults?.country' "$wifi"

# 先于 05_fw_defaults 写入板级默认值。U-Boot 可覆盖，wifi-scripts 只创建缺失的无线段。
python3 - "$base/board.d/04_ax6600_wifi" <<'PY'
import os
from pathlib import Path
import shlex
import sys

ssid, key = os.environ['WRT_SSID'], os.environ['WRT_WORD']
if not 1 <= len(ssid.encode()) <= 32 or not 8 <= len(key.encode()) <= 63:
    sys.exit("Invalid factory SSID or WPA passphrase length")
command = shlex.join(['ucidef_set_wireless', 'all', ssid, 'psk2', key])
Path(sys.argv[1]).write_text(f"""#!/bin/sh
. /lib/functions/uci-defaults.sh
board_config_update
ucidef_set_country CN
{command}
board_config_flush
""")
PY
chmod 755 "$base/board.d/04_ax6600_wifi"

# 旧的首次启动脚本会把新生成的配置当作升级配置，也会在未选 DoH 时创建空壳配置。
rm -f "$base/uci-defaults/99-default-wifi" "$base/uci-defaults/97-default-https-dns-proxy"
if grep -Fxq 'CONFIG_PACKAGE_https-dns-proxy=y' .config; then
  doh=feeds/packages/net/https-dns-proxy/files/etc/config/https-dns-proxy
  if [[ ! -f $doh ]]; then
    echo "::error::未找到 DoH 软件包配置 $doh，请检查 packages feed" >&2
    exit 1
  fi
  cp "$GITHUB_WORKSPACE/package/ax6600/https-dns-proxy" "$doh"
fi
if ! grep -Fxq 'CONFIG_PACKAGE_fstrim=y' .config; then
  rm -f "$base/init.d/fstrim" "$base/uci-defaults/98-default-fstrim"
fi

# 在生成最终 rootfs 时禁用，保留运行时手动 start 和 enable 的能力。
services="$GITHUB_WORKSPACE/patches/ax6600-services.patch"
if ! git apply --reverse --check "$services" 2>/dev/null; then
  git apply "$services"
fi
