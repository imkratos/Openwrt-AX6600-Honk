# OpenWrt AX6600 Honk 精简版

为京东云雅典娜 AX6600（RE-CS-02、IPQ6010）自动编译 OpenWrt。沿用 [原项目](https://github.com/ones20250/Openwrt-AX6600) 的设备配置、PURE 基础包、Wi-Fi 设置和编译脚本，预装 Honk、LuCI 管理界面和 Doona。为满足 6 MiB 内核分区限制，内核采用体积优化，固件从同次编译的内核生成独立 BTF，存放在 `/usr/lib/debug/boot/vmlinux`，Honk 初始状态为关闭，可在 LuCI 中配置后启用。

## 下载与编译

- [固件下载](https://github.com/imkratos/Openwrt-AX6600-Honk/releases) 提供 `factory.bin`、`sysupgrade.bin`、SHA-256 校验文件和完整编译配置。刷机步骤和固件类型说明见 [原项目刷机指南](https://github.com/ones20250/Openwrt-AX6600/blob/main/Docs/刷机救砖教程.md)。
- [GitHub Actions](https://github.com/imkratos/Openwrt-AX6600-Honk/actions) 每天北京时间 **06:00** 自动编译，成功后发布到 Releases。也可手动运行工作流并勾选「仅验证配置」，从运行记录下载最终 `.config`。
- 构建跟进 [IPQ 固件源码的 `owrt` 分支](https://github.com/ones20250/immortalwrt_ipq/tree/owrt)。编译配置只追加 [Honk 配置](Config/HONK.txt)，工作流固定了原项目脚本的版本。

固件在打包时从 [daeuniverse 官方 APK 源](https://openwrt.daeuniverse.org/zh-cn/) 安装 `honk`、`luci-app-honk` 和 `luci-i18n-daeuniverse-zh-cn`，保留公钥和带标签的软件源。快照版使用 25.12 源，实际安装版本见固件清单。
