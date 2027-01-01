# 京东云雅典娜 AX6600 · PURE + HONK

适用于 **RE-CS-02**（IPQ6010，`qualcommax/ipq60xx`）。本项目构建 **PURE + HONK** 固件，基于 [Openwrt-AX6600](https://github.com/ones20250/Openwrt-AX6600) 的 PURE 配置，预装 Honk v0.1.0-beta.8、Doona、GeoIP/GeoSite 数据、EasyTier 和 Tailscale 的核心与中文 LuCI 界面，以及 ZWRT 的 ZMesh 受控端。可以下载已发布的固件，也可以在 GitHub Actions 中自定义插件。

[下载固件](https://github.com/imkratos/Openwrt-AX6600-Honk/releases/latest) · [运行编译](https://github.com/imkratos/Openwrt-AX6600-Honk/actions/workflows/build.yml) · [自定义插件](#自定义插件) · [首次使用](#首次使用) · [刷机与救砖指南](https://github.com/ones20250/Openwrt-AX6600/blob/main/Docs/刷机救砖教程.md)

## 下载与刷机

- **下载已发布版本** · 打开[最新 Release](https://github.com/imkratos/Openwrt-AX6600-Honk/releases/latest)，核对标题中的固件版本和日期，展开 **Assets**。附件中的 `*.manifest` 列出该版本实际内置的软件包。
- **下载自己编译的版本** · 打开对应的 [Actions 运行记录](https://github.com/imkratos/Openwrt-AX6600-Honk/actions/workflows/build.yml)，从 **Artifacts** 下载 `AX6600-HONK-firmware` 并解压。非默认分支的固件只在这里提供。

| 文件 | 用途 |
| --- | --- |
| `*-factory.bin` | 通过兼容的 U-Boot 刷入，具体步骤见[上游刷机指南](https://github.com/ones20250/Openwrt-AX6600/blob/main/Docs/刷机救砖教程.md) |
| `*-sysupgrade.bin` | 从兼容的 OpenWrt 系统升级 |
| `sha256sums.txt` | 校验同次构建的镜像是否下载完整 |
| `Config-AX6600-HONK.txt` | 查看最终生效的完整编译配置 |
| `source-versions.txt` | 查看固件源码、设备脚本、插件仓库和 Git feeds 的实际提交 |
| `*.manifest` | 查询固件中已安装的软件包及版本 |

> [!WARNING]
> 刷机前请核对机身型号、引导程序和分区布局，备份原有配置并校验镜像。不要把 `factory.bin` 直接上传到京东云原厂系统的升级页面。

## 使用 GitHub Actions 编译

1. 在有运行权限的仓库中打开 **Actions → 编译 AX6600 PURE + HONK → Run workflow**。如果使用自己的 Fork，请先在该仓库启用 Actions。
2. 选择包含本工作流的分支。使用默认插件时，将「临时插件配置」留空。
3. 首次改插件时，建议勾选 **仅验证配置**。成功后下载 `AX6600-HONK-config`，打开其中的配置文件，搜索目标包名确认设置。
4. 确认后再次运行，使用相同的分支和临时配置，取消勾选 **仅验证配置**。编译完成后从 **Artifacts** 下载固件。

当前通过 **Run workflow** 手动触发构建，定时构建已停用。仅验证配置时上传配置文件和源码版本清单。

默认分支上通过镜像校验的完整构建使用 `latest` 标签。工作流先上传新版草稿，再为上一版自动发布的固件保留备份。核对新版的提交、Release ID、附件名称和大小后，仅清理这份备份，其他版本和标签不受影响。如果切换失败，工作流会尝试恢复旧版。若无法确认 GitHub 是否已完成发布，工作流会保留备份供核对。

## 自定义插件

例如，要开启网页终端 ttyd，同时关闭 Samba 的 LuCI 管理界面，可以任选下面一种方式。关闭管理界面后，后台服务可能仍由其他软件包引入。

**长期使用** · 编辑 [Config/Plugins.config](Config/Plugins.config)，每行一项，提交到编译分支。

```text
CONFIG_PACKAGE_luci-app-ttyd=y
CONFIG_PACKAGE_luci-app-samba4=n
```

**只改本次** · 在「临时插件配置」中粘贴下面这一行。多项之间用反斜杠和字母 n（`\n`）分隔。

```text
CONFIG_PACKAGE_luci-app-ttyd=y\nCONFIG_PACKAGE_luci-app-samba4=n
```

`y` 表示编入固件，`n` 表示关闭。以 `#` 开头的行是注释。相同选项按以下顺序覆盖，越靠右优先级越高。

**上游 PURE 配置 → HONK 配置 → 仓库插件配置 → 本次手动输入**

工作流会在合并插件选项后检查软件包的构建依赖。例如，选入 `CONFIG_PACKAGE_ripgrep=y` 时会启用预编译的 Rust 工具链。

要完全关闭 EasyTier，将 `luci-app-easytier` 和 `easytier-noweb` 两项都设为 `n`。要完全关闭 Tailscale，将 `tailscale`、`luci-app-tailscale-community` 和 `luci-i18n-tailscale-community-zh-cn` 三项都设为 `n`。不需要 ZMesh 受控端时，将 `CONFIG_PACKAGE_zmesh-agent=n`。

<details>
<summary>添加第三方软件源，或排查「插件配置未生效」</summary>

1. **确认包名。** 在完整配置中搜索 `CONFIG_PACKAGE_`。LuCI 界面与后台程序通常有各自的包名。
2. **确认源码。** 新增软件源可在 [feeds.conf.extra](feeds.conf.extra) 中追加 `src-git` 行，再在插件配置中选入对应的包。需要替换已有插件或单独拉取源码时，编辑 [scripts/prepare-packages.sh](scripts/prepare-packages.sh)。
3. **确认依赖。** [配置脚本](scripts/configure.sh) 会在 `make defconfig` 后核对用户指定的选项。若依赖缺失，或其他插件强制选回已关闭的包，验证会失败并显示对应选项。HONK 及其必要依赖必须保留，关闭这些包会使验证失败。

</details>

## 首次使用

全新刷入时，默认管理地址为 `http://192.168.10.1/`，Wi-Fi 名称为 `OWRT`，初始无线密码为 `12345678`，默认国家码为 `CN`。引导程序提供的无线设置优先。首次登录后请立即设置管理密码并修改无线密码。保留配置升级时，以设备原有设置为准。

全新安装时，HTTPS DNS Proxy 默认不启动，预设 DNSPod 和阿里 DNS，不强制重定向客户端 DNS。fstrim 默认每周日凌晨 4 点执行，可用 `/etc/init.d/fstrim start` 手动运行。升级时保留已有的 crontab。

### 启用 Honk 和 Doona

1. 全新安装时，Honk 服务默认关闭。在 LuCI 的 **服务 → honk** 中启动，需要时勾选开机自动启动。
2. 从局域网打开 `http://192.168.10.1:9527/`。如果修改过 LAN 地址，请使用路由器的实际 IP。
3. 首次访问 Doona 时创建管理员账户，再添加节点或订阅并设置路由规则。初始配置下流量直连。

HONK 已包含核心和管理界面，无需重复执行[官方安装指南](https://daeuniverse.org/zh-CN/openwrt/)中的 APK 安装命令。本项目不预置 daeuniverse APK 源，Honk 默认随固件更新。

### 启用 EasyTier 和 Tailscale

全新刷机时，两套组网服务默认关闭。

- **EasyTier** · 打开 LuCI 的 **VPN → EasyTier**，填写组网配置后启用。固件已内置 `/usr/bin/easytier-core` 和 `/usr/bin/easytier-cli`，并将 `/etc/easytier/` 纳入升级备份。
- **Tailscale** · 打开 LuCI 的 **VPN → Tailscale**，启用服务并登录。固件将默认状态目录 `/etc/tailscale/` 纳入升级备份。从手动安装的旧固件首次迁移，或修改过 `state_file` 时，先用 `sysupgrade -l` 确认备份包含 `/etc/config/tailscale` 和实际状态文件，缺少的路径可加入 `/etc/sysupgrade.conf`。升级后在 LuCI 确认设备仍以原身份连接 Tailnet，并检查已配置的子网路由。

### 将 AX6600 接入 ZWRT 主控

固件预装 `zmesh-agent` 并默认开机启动。Mesh 回程使用网线，AX6600 的 Wi-Fi 可继续作为客户端接入点，由 ZWRT 主控下发配置。首次配对请用网线管理 AX6600，因为配置下发可能重载无线。

1. 先把 AX6600 配置为桥接 AP。给它分配与主控同网段且不冲突的管理地址，关闭节点 LAN 上的 DHCP 和 IPv6 RA/DHCPv6 服务。用网线连接主控 LAN 和 AX6600 LAN，确认两端处在同一二层网络，并启用 AX6600 上要纳管的无线 AP。
2. 确认纳管范围。默认只同步 `default_radio0`、`default_radio1`、`default_radio2` 中已启用、只属于 `lan` 的具名 AP。匿名接口、停用接口、访客网络和跨网络接口不参与 SSID 和密码同步。若自定义了无线段名，可用以下命令替换名单，按实际情况修改段名。信道、功率等射频设置仍由同一射频上的接口共享。

   ```sh
   uci set zmesh.global.managed_ifaces='home_2g home_5g'
   uci commit zmesh
   /etc/init.d/zmesh-agent restart
   ```

3. 在 ZWRT 的 ZMesh 页面配置主控 Wi-Fi 名称和密码。按住 AX6600 上的 **MESH** 键至少 3 秒后松开，然后在 120 秒内打开主控的配对窗口。

   ```sh
   zmesh-ctl pair start
   zmesh-ctl nodes
   ```

4. 在主控的节点列表中核对 AX6600 的 `br-lan` MAC，并确认节点的 AP 已应用主控配置。在 AX6600 上可用 `cat /tmp/zmesh-agent/status.json` 查看 `backend`、`controller_mac` 和 `configured`，用 `logread -e zmesh-agent` 排查失败。

配对成功后，节点会保存主控 MAC，重启后可重新连接同一个主控。更换主控时，先在节点在线的情况下从主控解绑，再长按 MESH 键配对。若旧主控已不可用，在 AX6600 上删除 `/etc/zmesh-controller`，执行 `/etc/init.d/zmesh-agent restart`，然后长按 MESH 键。解绑后，已下发的 Wi-Fi 配置可在节点上按需修改。若把默认网桥 `br-lan` 改成了其他名字，可在 `zmesh.global.bridge` 中设置实际网桥。

如需停用受控端，将 `zmesh.global.agent_enabled` 设为 `0`，执行 `uci commit zmesh` 和 `/etc/init.d/zmesh-agent stop`。再次启用时将该选项设为 `1` 并提交配置，然后长按 MESH 键。已下发的无线配置需在节点上按需恢复。

## 构建来源与维护

工作流会离线模拟发布切换和回滚，在打补丁后的 ZWRT 源码上验证 AP 选择、无线提交失败、分频同步和 802.11r 重试。完整构建还会解包 factory 镜像，核对无线初始化、DoH、fstrim 和 ZMesh 的实际安装状态。

- **固件与设备** · [工作流](.github/workflows/build.yml) 跟进 [immortalwrt_ipq 的 owrt 分支](https://github.com/ones20250/immortalwrt_ipq/tree/owrt)，固定使用 [Openwrt-AX6600 的设备配置和脚本](https://github.com/ones20250/Openwrt-AX6600/tree/1c9796ae5d2d4c79a3caf4e4e980ee429a4d573c)。工作流参考 [zwrt-actions](https://github.com/imkratos/zwrt-actions)，使用独立的 HONK 软件源、源码缓存和固件清单校验。
- **Honk** · [HONK 配置](Config/HONK.txt) 通过 OpenWrt 包依赖选入 [Honk 核心](https://github.com/daeuniverse/honk/tree/v0.1.0-beta.8) 和[官方包定义](https://github.com/daeuniverse/openwrt-packages/tree/dc6714316c6a56522da8395e6c18e6122541954e)。升级时同步核对两份源码的提交和[编译工具链](scripts/prepare-honk.sh)。
- **组网插件** · EasyTier 使用固定提交的 [官方 OpenWrt 包](https://github.com/EasyTier/luci-app-easytier/tree/309d79da3c7672ee7ad68e91def2393e0f19cc28)。升级 EasyTier 时同步更新构建工作流中的提交和 [ARM64 核心下载校验值](patches/easytier-build.patch)。Tailscale 核心、Community LuCI 和中文包来自 ImmortalWrt feeds，实际版本见构建产物中的 manifest。
- **ZMesh** · `zmesh-agent` 来自固定提交的 [ZWRT 受控端包](https://github.com/fxfall/ZWRT/tree/cd3c1afae15d73504d48dd19ca2ae8ddf6ff5c13/package/fxfall/zmesh-agent)。升级时核对 [有线配对补丁](patches/zmesh-agent-wired.patch)、OpenWrt/mac80211 后端和 MESH 键处理脚本。
- **内核与 BTF** · AX6600 的内核分区大小为 6 MiB。构建时启用内核体积优化，从同次编译的内核生成[独立 BTF](package/vmlinux-btf/Makefile)，安装到 `/usr/lib/debug/boot/vmlinux`。发布前检查 factory 镜像中的 SquashFS 是否从 6 MiB 处开始。
