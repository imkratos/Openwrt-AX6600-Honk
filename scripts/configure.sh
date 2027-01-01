#!/usr/bin/env bash
set -euo pipefail

upstream="$GITHUB_WORKSPACE/upstream"
cat "$upstream/Config/$WRT_CONFIG.txt" "$upstream/Config/GENERAL_AX6600.txt" > .config
cat "$GITHUB_WORKSPACE/Config/HONK.txt" >> .config
bash "$upstream/.github/scripts/prepare-i2c-tools.sh"
bash "$upstream/Scripts/Settings.sh"

# 仅允许覆盖插件。用源码自带的 kconfig.pl 合并，后写的同名项生效。
{
  cat "$GITHUB_WORKSPACE/Config/Plugins.config"
  printf '\n%s\n' "${PLUGIN_OVERRIDES:-}" | sed 's/\\n/\n/g'
} | awk '
  { sub(/\r$/, "") }
  /^[[:space:]]*(#|$)/ { next }
  /^CONFIG_PACKAGE_[A-Za-z0-9_.+-]+=[yn]$/ { print; next }
  { print "::error::插件格式应为 CONFIG_PACKAGE_包名=y 或 =n，第 " NR " 行有误" > "/dev/stderr"; exit 1 }
' > .plugins
perl scripts/kconfig.pl .plugins > .plugins.final
perl scripts/kconfig.pl + .config .plugins.final > .config.seed
cp .config.seed .config
# 工具链检测同时读取 .config 和 tmp/.packageinfo，必须能看到本次选配及其构建依赖。
make prepare-tmpinfo -j"$(nproc)"
bash "$upstream/.github/scripts/prepare-build-host.sh"
make defconfig -j"$(nproc)"

required=(TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_jdcloud_re-cs-02
  PACKAGE_firewall4 PACKAGE_luci-app-athena-led PACKAGE_fullconenat-sonic
  PACKAGE_kmod-nft-offload PACKAGE_luci-app-firewall
  KERNEL_CC_OPTIMIZE_FOR_SIZE KERNEL_DEBUG_INFO KERNEL_BPF_EVENTS
  KERNEL_CGROUP_BPF PACKAGE_vmlinux-btf PACKAGE_kmod-sched-bpf
  PACKAGE_kmod-veth PACKAGE_kmod-nft-queue PACKAGE_kmod-nfnetlink-queue
  PACKAGE_honk PACKAGE_honk-geodata PACKAGE_v2ray-geoip PACKAGE_v2ray-geosite
  PACKAGE_luci-app-honk PACKAGE_luci-lib-daeuniverse
  PACKAGE_luci-i18n-daeuniverse-zh-cn)
if grep -Eq '^CONFIG_KERNEL_(CC_OPTIMIZE_FOR_PERFORMANCE|DEBUG_INFO_BTF|DEBUG_INFO_REDUCED)=y$' .config; then
  echo '::error::HONK 需要体积优化、完整 DWARF 和独立 BTF'
  exit 1
fi
for symbol in "${required[@]}"; do
  grep -Fxq "CONFIG_$symbol=y" .config || { echo "::error::未启用 CONFIG_$symbol"; exit 1; }
done

while IFS= read -r setting; do
  if grep -Fxq "$setting" .config; then
    continue
  fi
  if [[ $setting == '# '*" is not set" ]]; then
    symbol=${setting#\# }
    symbol=${symbol%" is not set"}
    # 关闭依赖后，Kconfig 可能省略不可见的包选项。
    if ! grep -Fxq -e "${symbol}=y" -e "${symbol}=m" .config &&
      awk -v symbol="${symbol#CONFIG_}" '
        ($1 == "config" || $1 == "menuconfig") && $2 == symbol { found = 1; exit }
        END { exit !found }
      ' tmp/.config-package.in; then
      continue
    fi
  fi
  echo "::error::插件配置未生效，请检查软件源、包名和依赖关系 — $setting"
  exit 1
done < .plugins.final

if grep -Fxq 'CONFIG_PACKAGE_zmesh-agent=y' .config; then
  grep -Fxq 'CONFIG_ZMESH_AGENT_MOD_ZWRT=y' .config || {
    echo '::error::AX6600 的 zmesh-agent 需要 OpenWrt/mac80211 后端'
    exit 1
  }
  if grep -Fxq 'CONFIG_ZMESH_AGENT_NO_WSC=y' .config; then
    echo '::error::AX6600 的 zmesh-agent 需要 WSC 用于 ZMesh 有线配对'
    exit 1
  fi
  grep -Fxq 'CONFIG_WIFI_SCRIPTS_WPS_BUTTON_DISABLED=y' .config || {
    echo '::error::AX6600 的 MESH 键需要由 zmesh-agent 接管'
    exit 1
  }
fi

bash "$GITHUB_WORKSPACE/scripts/prepare-defaults.sh"
