# AX6600 OpenWrt 自定义编译

适用于京东云雅典娜 AX6600（RE-CS-02、IPQ6010）。使用 [ones20250/Openwrt-AX6600](https://github.com/ones20250/Openwrt-AX6600/tree/c25bf2a46c304a05efce49e8048da22935baefd4) 的 Wi-Fi 设备配置、基础包和设置脚本，跟进 [immortalwrt_ipq 的 owrt 分支](https://github.com/ones20250/immortalwrt_ipq/tree/owrt)。软件源和自定义包的处理顺序参考 [Actions-Airoha](https://github.com/zanbzx/Actions-Airoha)。

| 版本 | 默认包含 |
| --- | --- |
| HONK | PURE 加 Honk、LuCI 中文管理界面和内置 Doona，默认不启动服务 |
| PURE | [上游基础配置](https://github.com/ones20250/Openwrt-AX6600/blob/c25bf2a46c304a05efce49e8048da22935baefd4/Config/GENERAL_AX6600.txt)，含无线、LED、文件共享等 |
| PLUS | PURE 加[上游扩展包](https://github.com/ones20250/Openwrt-AX6600/blob/c25bf2a46c304a05efce49e8048da22935baefd4/Config/GENERAL_AX6600_PLUS.txt)，含 OpenClash、PassWall2、Docker、AdGuard Home 等 |

## 编译与下载

1. 在 [Actions](https://github.com/imkratos/Openwrt-AX6600-Honk/actions/workflows/build.yml) 点 **Run workflow**，选择分支和版本。勾选「仅验证配置」可先检查插件选择，下载产物中的完整配置。
2. 完整编译成功后，从该次运行的 **Artifacts** 下载固件、软件包清单、配置和 SHA-256 校验文件。刷机前核对机型和校验值，镜像用途见[原项目刷机指南](https://github.com/ones20250/Openwrt-AX6600/blob/main/Docs/刷机救砖教程.md)。
3. 仅默认分支的完整构建会发布到 [Releases](https://github.com/imkratos/Openwrt-AX6600-Honk/releases)。工作流在默认分支每天北京时间 02:00 定时编译 HONK。

## 增删插件

**长期修改**请编辑 [Config/Plugins.config](Config/Plugins.config)，所有版本都会读取。例如，开启网页终端并关闭 Samba 的 LuCI 管理界面，可以写入以下两行。

```text
CONFIG_PACKAGE_luci-app-ttyd=y
CONFIG_PACKAGE_luci-app-samba4=n
```

**只改一次**可在手动运行的「临时插件配置」中填写 `CONFIG_PACKAGE_luci-app-ttyd=y\nCONFIG_PACKAGE_luci-app-samba4=n`。多项用字面量 `\n` 分隔。相同选项按「上游基础 → 版本配置 → 仓库插件配置 → 手动输入」覆盖，最后一项生效。

- `y` 表示编入固件，`n` 表示关闭。LuCI 界面和后台程序可能是不同软件包。缺包或依赖强制选回时，验证会指出未生效的配置项。要去掉整套 Honk，直接选 PURE。
- 要添加外部软件源，在 [feeds.conf.extra](feeds.conf.extra) 追加 `src-git` 行。要替换已有插件或拉取独立源码，编辑 [scripts/prepare-packages.sh](scripts/prepare-packages.sh) 对应阶段，再在插件配置中选入。PLUS 专用的外部包默认只在 PLUS 构建中拉取。

## Honk 的编译和使用

[HONK 配置](Config/HONK.txt) 通过 OpenWrt 包依赖选入 [Honk 核心](https://github.com/daeuniverse/honk/tree/v0.1.0-beta.7) 和[官方 LuCI 包](https://github.com/daeuniverse/openwrt-packages/tree/2feceaca37f9f54754a95a574a86220f508854ac)。工作流固定这两份源码的提交，按核心源码指定的工具链交叉编译，并嵌入经校验的 Doona 资源。更新版本时需同步核对包定义中的版本和工作流里的源码提交。

AX6600 的内核分区只有 6 MiB。HONK 对内核做体积优化，并从同次编译的内核生成独立 BTF，安装在 `/usr/lib/debug/boot/vmlinux`。不要混用其他版本内核的 BTF。

全新刷入 HONK 后，可在 LuCI 的「服务 → honk」中启用，再从局域网访问 `http://192.168.10.1:9527/`。保留配置升级时请使用实际 LAN IP。固件已包含 Honk，无需重复执行[官方安装指南](https://daeuniverse.org/zh-CN/openwrt/)中的 APK 安装命令。此版本不预置第三方 APK 源，默认随固件更新。
