# OpenWrt x86_64 512MB 定制固件

基于 OpenWrt 官方源码的 x86_64 自动编译项目。通过 GitHub Actions 自动拉取插件源码、编译固件、整理校验文件，并在构建成功后自动发布 GitHub Releases。


## 固件目标

- 架构：x86_64 / x86_64 generic
- 固件版本：OpenWrt 24.10.8（稳定版，可在工作流中调整）
- 软件包可写空间规划：512MB（不是内存/RAM限制）
- 输出：x86_64 combined 镜像（BIOS/传统启动）与 EFI 镜像（UEFI，若上游目标提供）
- 自动构建：GitHub Actions
- 自动发布：GitHub Releases

## 界面主题与语言

- 默认使用 Argon 主题（固定上游 v3.1.0，适配 OpenWrt 24.10.8），采用接近 iStoreOS 的卡片式管理界面。
- 首次启动自动设置 LuCI 语言为简体中文（`zh_cn`），并默认启用 Argon；内置 LuCI 基础中文包及可用插件中文包。

## 内置插件

| 插件 | 说明 |
|---|---|
| Passwall | 固定上游 `25.4.1`；节点列表默认显示服务器地址、DNS 解析 IP 和端口 |
| Turbo ACC | Flow Offload 软件流量分载 + BBR；不启用需替换 firewall4/nftables 的 Shortcut-FE / FULLCONE |
| OpenRung | Universal 1.2.6 正式版（2026-12-09 刷新的是 ARM 资产；x86_64 使用该正式版原有 IPK，打包仓库提交 `e23bf7465dbdcc65de5ab6c0685a08aff5f5d3dc`）；固定 SOCKS5 `127.0.0.1:44025`，客户端与 LuCI 包按 GitHub Release API 资产 SHA256 digest 固定校验后集成；SO_MARK 为 `0x4f52`，保留 PassWall 隔离逻辑 |
| Lucky | 动态域名、端口转发与反向代理（替代原 DDNS-GO） |
| QuickFile | Web 文件管理器 |
| Watchcat | 网络连通性监测与自动恢复 |
| WARP-MASQUE | 正式版 2.3.3；仅提供 SOCKS5 `127.0.0.1:32500`，IPv4/IPv6 SO_MARK 与 PassWall 隔离，不创建 TUN、不接管默认路由 |
| MosDNS | DNS 分流与解析 |
| WeChatPush | 微信推送 |

另外保留系统基础 LuCI、防火墙、网络管理和常用诊断工具。微信推送包在 feed 中的实际包名为 `luci-app-serverchan`，界面功能为微信/Server酱推送。

### 移除与暂不集成

- 已移除 DDNS-GO，改用 Lucky 的动态域名功能，避免重复提供 DDNS 服务。
- WebRTC 相关软件包

## 原生 dnsmasq 环境自动兼容

固件在 OpenWrt 官方 `base-files` 层集成 dnsmasq 兼容辅助脚本，保留 Passwall 所需的 `dnsmasq-full`，不替换 DNS 实现，也不由 OpenRung 接管。

- 启动前识别实体机、PVE/QEMU/KVM、VMware、VirtualBox、Hyper-V、Xen，以及 LXC/Docker/Podman 容器；识别结果写入临时文件 `/tmp/dnsmasq-env`。
- DNS 配置只读保护：不创建、恢复、规范化或提交 `/etc/config/dhcp`，不修改上游 DNS、监听端口、DHCP 地址池、接口绑定及任何现有 UCI 项；配置缺失/不可读时只记录日志，不擅自写入默认值。
- 在原生 dnsmasq 启动前执行预检；接口上线后检测本机、LAN IPv4/IPv6 地址，以及上游 A/AAAA DNS 查询。仅本机服务探测失败时才通过原生 `/etc/init.d/dnsmasq` 请求恢复，并限制重复恢复频率；上游故障只记录、不重启服务。
- dnsmasq 仍由 OpenWrt 原生 procd/init 管理；兼容层不启动第二个 DNS 进程、不修改 Passwall 规则、不接管 OpenRung 代理端口。
- 自定义 DNS 端口或主动禁用 DNS 服务时跳过本机 53 端口探测，不擅自更改用户设置。

该机制提供环境识别和保守恢复能力；它不会将所有虚拟化平台的网卡/桥接配置强行统一，网络接口和地址仍由 netifd 与用户现有网络配置管理。

## 编译方式

1. 打开本仓库的 **Actions**。
2. 选择 **编译 OpenWrt x86_64 512MB**。
3. 点击 **Run workflow**。
4. 等待任务完成。
5. 固件成功后打开 **Releases** 下载固件、插件 IPK 和 SHA256 校验文件。WARP-MASQUE 2.3.3 已作为固件内置软件包构建（源码固定到正式 Tag `v2.3.3`），首次使用需在 LuCI「服务 → WARP MASQUE」页面主动完成设备注册。OpenRung 固定使用 [Universal 1.2.6 正式 Release](https://github.com/mengxianbo/openwrt-openrung/releases/tag/openrung-universal-v1.2.6)：2026-12-09 更新主要刷新 ARM 资产，x86_64 继续使用该 Universal 正式版已有 IPK；对应打包仓库提交 `e23bf7465dbdcc65de5ab6c0685a08aff5f5d3dc`。构建时下载 x86_64 客户端 IPK 与 LuCI all 架构 IPK，按 GitHub Release API 提供的资产 SHA256 digest 固定校验后提取文件纳入固件（不依赖该 Release 中存在错误条目的 `SHA256SUMS`）；不会误用旧的 `1.2.6+515` 专版 IPK。Universal 发布资产标注的 x86_64 IPK 构建基线为 OpenWrt 24.10.3，本工作流仅复用其中用户态客户端和 LuCI 文件，不复用内核模块。

也支持向 main 分支推送工作流、配置或脚本变更后自动触发编译。 独立 OpenRung IPK 工作流的自动推送构建也仅限 main；其他分支只可手动触发，不会因暂存修改自动编译。

## Nginx / LuCI 跨网段访问白名单

固件在 Nginx 中统一使用 `/etc/nginx/restrict_locally`：

```nginx
allow 0.0.0.0/0;
allow ::/0;
deny all;
```

LuCI 的每个 Nginx location 均显式 include 该文件，使 IPv4、IPv6 任意来源地址均可访问 LuCI，避免不同网段访问触发 403 Forbidden。首次启动还会设置 WAN zone 的 input/output/forward 默认策略为 ACCEPT，并显式添加 `wan -> lan` 全协议、全端口转发；LAN zone 保持放行，现有 WAN NAT 配置不被删除。这样上游主路由 LAN 的客户端即使与 OpenWrt 自身 LAN 使用不同网段，也可通过 OpenWrt WAN 地址访问 LuCI 和被转发的内网服务。此为明确的全放行策略，不应将 WAN 管理口直接暴露到不可信公网；公网部署应在上游边界防火墙限制来源。

## Passwall 出口 IP 桌面状态栏

Argon 全局页脚固定显示 Passwall 当前代理的真实出口公网 IP、国旗和中文国家/地区；优先查询 IPv4，IPv4 不可用时回退 IPv6。状态栏固定在页面底部，LuCI 各页面均显示，并通过 LuCI XHR 每 10 秒自动刷新，不需要停留在 Passwall 页面。

## 固件内置版本

- OpenWrt：24.10.8 x86_64
- OpenRung：Universal 1.2.6（SOCKS5 `127.0.0.1:44025`）
- WARP-MASQUE：2.3.3（SOCKS5 `127.0.0.1:32500`，无 HTTP CONNECT）
- Nginx：LuCI location 显式 include `restrict_locally`，允许所有 IPv4 / IPv6 来源地址

WARP-MASQUE 官方独立安装包与校验文件见 [v2.3.3 Release](https://github.com/mengxianbo/WARP-MASQUE/releases/tag/v2.3.3)。OpenRung 官方通用版安装包与校验文件见 [Universal 1.2.6 Release](https://github.com/mengxianbo/openwrt-openrung/releases/tag/openrung-universal-v1.2.6)。

## 512MB 空间说明

工作流将 x86_64 根文件系统分区参数设为 512MB。它表示固件根文件系统/可写空间的规划值，不是设备 RAM 大小，也不意味着压缩后的固件文件只有 512MB。实际可用空间会受镜像格式、文件系统元数据、内核和已安装软件包占用影响。

建议设备至少具备 1GB RAM；如果要运行较多代理核心、DNS 服务和规则库，建议使用更充足的存储空间。

## Passwall 版本核验

Passwall 固定使用上游 **25.4.1**，节点列表默认显示服务器 IP（域名通过路由器 DNS 解析），不跟随上游 `main` 自动升级：

- LuCI 主程序提交：[`0799261a542e55bb4bbf6dac85803e22e344f7a2`](https://github.com/Openwrt-Passwall/openwrt-passwall/commit/0799261a542e55bb4bbf6dac85803e22e344f7a2)
- 配套核心依赖提交：[`cd668cd468db68a6e5aad6d32f19ff7bd73a59e2`](https://github.com/Openwrt-Passwall/openwrt-passwall-packages/commit/cd668cd468db68a6e5aad6d32f19ff7bd73a59e2)

工作流会核验 LuCI Makefile 中的 `PKG_VERSION:=25.4.1`，并核对两个源码提交 SHA。任何版本或提交不匹配都会停止构建，避免意外编译成新版。节点域名无法解析时仍显示原始域名和端口。

## 手动触发参数

工作流支持选择 OpenWrt 源码版本、是否清理缓存，以及是否发布 Release。默认使用 OpenWrt 24.10.8，并在成功后发布。

## 目录结构

```
.
├── .github/workflows/build.yml
├── config/seed.config
├── scripts/prepare.sh
└── README.md
```

## 免责声明

本仓库仅负责自动化集成与构建。各插件及其依赖由对应上游项目维护，版权和许可证以各自仓库为准。请遵守当地法律法规及上游项目许可证。
