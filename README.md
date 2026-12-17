# 京东云雅典娜 AX6600 · OpenWrt

适用于 **RE-CS-02**（IPQ6010，`qualcommax/ipq60xx`）。可直接下载已发布的固件，也可以在 GitHub Actions 里选版本、增删插件，编译自己的固件。

[下载固件](https://github.com/imkratos/Openwrt-AX6600-Honk/releases/latest) · [运行编译](https://github.com/imkratos/Openwrt-AX6600-Honk/actions/workflows/build.yml) · [自定义插件](#自定义插件) · [首次使用](#首次使用) · [刷机与救砖指南](https://github.com/ones20250/Openwrt-AX6600/blob/main/Docs/刷机救砖教程.md)

## 选择版本

| 版本 | 适用需求 | 默认配置 |
| --- | --- | --- |
| **HONK**（默认） | 使用 Honk 和 Doona | PURE 基础包 + Honk 核心、中文 LuCI 管理界面、内置 Doona |
| **PURE** | 只用基础功能，或从精简配置开始加插件 | Wi-Fi、LED 点阵屏、Samba 文件共享、USB 存储等 |
| **PLUS** | 同时使用多项网络和容器服务 | PURE 基础包 + OpenClash、PassWall2、Docker、AdGuard Home、DDNS、ttyd 等 |

HONK 和 PLUS 都从 PURE 扩展，PLUS 默认不含 Honk。每次构建实际安装的软件包和版本见随固件提供的 `.manifest` 文件。

## 下载与刷机

- **下载已发布版本** · 打开[最新 Release](https://github.com/imkratos/Openwrt-AX6600-Honk/releases/latest)，核对标题中的固件版本和日期，展开 **Assets**。
- **下载自己编译的版本** · 打开对应的 [Actions 运行记录](https://github.com/imkratos/Openwrt-AX6600-Honk/actions/workflows/build.yml)，从 **Artifacts** 下载 `AX6600-版本-firmware` 并解压。非默认分支的固件只在这里提供。

| 文件 | 用途 |
| --- | --- |
| `*-factory.bin` | 通过兼容的 U-Boot 刷入，具体步骤见[上游刷机指南](https://github.com/ones20250/Openwrt-AX6600/blob/main/Docs/刷机救砖教程.md) |
| `*-sysupgrade.bin` | 从兼容的 OpenWrt 系统升级 |
| `sha256sums.txt` | 校验同次构建的镜像是否下载完整 |
| `Config-AX6600-版本.txt` | 查看最终生效的完整编译配置 |
| `*.manifest` | 查询固件中已安装的软件包及版本 |

> [!WARNING]
> 刷机前请核对机身型号、引导程序和分区布局，备份原有配置并校验镜像。不要把 `factory.bin` 直接上传到京东云原厂系统的升级页面。

## 使用 GitHub Actions 编译

1. 在有运行权限的仓库中打开 **Actions → 编译 AX6600 OpenWrt → Run workflow**。如果使用自己的 Fork，请先在该仓库启用 Actions。
2. 选择包含本工作流的分支和固件版本。使用默认插件时，将「临时插件配置」留空。
3. 首次改插件时，建议勾选 **仅验证配置**。成功后下载 `AX6600-版本-config`，打开其中的配置文件，搜索目标包名确认设置。
4. 确认后再次运行，使用相同的版本和临时配置，取消勾选 **仅验证配置**。编译完成后从 **Artifacts** 下载固件。

每天北京时间 **02:00** 自动编译 HONK。默认分支上通过镜像校验的完整构建（包括手动编译）共用一个 `latest` 标签。每次发布后只保留最新一次构建的 Release，自动删除历史 Release 和对应标签。仅验证配置时不生成固件，也不发布。

## 自定义插件

例如，要开启网页终端 ttyd，同时关闭 Samba 的 LuCI 管理界面，可以任选下面一种方式。关闭管理界面后，后台服务可能仍由其他软件包引入。

**长期使用** · 编辑 [Config/Plugins.config](Config/Plugins.config)，每行一项，提交到编译分支。三个版本都会读取该文件。

```text
CONFIG_PACKAGE_luci-app-ttyd=y
CONFIG_PACKAGE_luci-app-samba4=n
```

**只改本次** · 在「临时插件配置」中粘贴下面这一行。多项之间用反斜杠和字母 n（`\n`）分隔。

```text
CONFIG_PACKAGE_luci-app-ttyd=y\nCONFIG_PACKAGE_luci-app-samba4=n
```

`y` 表示编入固件，`n` 表示关闭。以 `#` 开头的行是注释。相同选项按以下顺序覆盖，越靠右优先级越高。

**上游基础配置 → 版本配置 → 仓库插件配置 → 本次手动输入**

<details>
<summary>添加第三方软件源，或排查「插件配置未生效」</summary>

1. **确认包名。** 在完整配置中搜索 `CONFIG_PACKAGE_`。LuCI 界面与后台程序通常有各自的包名。
2. **确认源码。** PLUS 专用的外部插件只在 PLUS 构建中拉取。新增软件源可在 [feeds.conf.extra](feeds.conf.extra) 中追加 `src-git` 行，再在插件配置中选入对应的包。需要替换已有插件或单独拉取源码时，编辑 [scripts/prepare-packages.sh](scripts/prepare-packages.sh)。
3. **确认依赖。** [配置脚本](scripts/configure.sh) 会在 `make defconfig` 后核对用户指定的选项。若依赖缺失，或其他插件强制选回已关闭的包，验证会失败并显示对应选项。想完全移除 Honk 时，请直接选择 PURE。

</details>

## 首次使用

全新刷入时，默认管理地址为 `http://192.168.10.1/`，Wi-Fi 名称为 `OWRT`，初始无线密码为 `12345678`。首次登录后请立即设置管理密码并修改无线密码。保留配置升级时，以设备原有设置为准。

### 启用 Honk 和 Doona

1. 全新安装的 HONK 默认关闭服务。在 LuCI 的 **服务 → honk** 中启动，需要时勾选开机自动启动。
2. 从局域网打开 `http://192.168.10.1:9527/`。如果修改过 LAN 地址，请使用路由器的实际 IP。
3. 首次访问 Doona 时创建管理员账户，再添加节点或订阅并设置路由规则。初始配置下流量直连。

HONK 已包含核心和管理界面，无需重复执行[官方安装指南](https://daeuniverse.org/zh-CN/openwrt/)中的 APK 安装命令。本项目不预置 daeuniverse APK 源，Honk 默认随固件更新。

## 构建来源与维护

- **固件与设备** · [工作流](.github/workflows/build.yml) 跟进 [immortalwrt_ipq 的 owrt 分支](https://github.com/ones20250/immortalwrt_ipq/tree/owrt)，固定使用 [Openwrt-AX6600 的设备配置和脚本](https://github.com/ones20250/Openwrt-AX6600/tree/c25bf2a46c304a05efce49e8048da22935baefd4)。插件处理顺序参考 [Actions-Airoha](https://github.com/zanbzx/Actions-Airoha)。
- **Honk** · [HONK 配置](Config/HONK.txt) 通过 OpenWrt 包依赖选入 [Honk 核心](https://github.com/daeuniverse/honk/tree/v0.1.0-beta.7) 和[官方包定义](https://github.com/daeuniverse/openwrt-packages/tree/2feceaca37f9f54754a95a574a86220f508854ac)。升级时同步核对两份源码的提交和[编译工具链](scripts/prepare-honk.sh)。
- **内核与 BTF** · AX6600 的内核分区只有 6 MiB。HONK 启用内核体积优化，从同次编译的内核生成[独立 BTF](package/vmlinux-btf/Makefile)，安装到 `/usr/lib/debug/boot/vmlinux`。不要混用其他内核的 BTF。
