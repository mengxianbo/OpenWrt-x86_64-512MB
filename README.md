# OpenWrt x86_64 512MB 定制固件

基于 OpenWrt 官方源码的 x86_64 自动编译项目。通过 GitHub Actions 自动拉取插件源码、编译固件、整理校验文件，并在构建成功后自动发布 GitHub Releases。


## 固件目标

- 架构：x86_64 / x86_64 generic
- 固件版本：OpenWrt 24.10.3（可在工作流中调整）
- 软件包可写空间规划：512MB（不是内存/RAM限制）
- 输出：x86_64 combined 镜像（BIOS/传统启动）与 EFI 镜像（UEFI，若上游目标提供）
- 自动构建：GitHub Actions
- 自动发布：GitHub Releases

## 界面主题与语言

- 默认使用 Argon 主题（固定上游 v3.1.0，适配 OpenWrt 24.10.3），采用接近 iStoreOS 的卡片式管理界面。
- 首次启动自动设置 LuCI 语言为简体中文（`zh_cn`），并默认启用 Argon；内置 LuCI 基础中文包及可用插件中文包。

## 内置插件

| 插件 | 说明 |
|---|---|
| Passwall | 固定上游 `25.4.1`；节点列表默认显示服务器地址、DNS 解析 IP 和端口 |
| AdGuard Home | 官方 `v1.1.0-b.1` x86_64 预编译版；首次打开网页管理界面使用安装向导设置管理员账号和密码 |
| Turbo ACC | Flow Offload 软件流量分载 + BBR；不启用需替换 firewall4/nftables 的 Shortcut-FE / FULLCONE |
| OpenRung | 使用本账号维护的 OpenRung OpenWrt 打包项目 |
| Lucky | 动态域名、端口转发与反向代理（替代原 DDNS-GO） |
| QuickFile | Web 文件管理器 |
| Watchcat | 网络连通性监测与自动恢复 |
| AirPlay2 | AirPlay 2 音频接收 |
| WARP-MASQUE | Cloudflare WARP MASQUE 本机 SOCKS5 / HTTP 代理（默认 127.0.0.1:32500 / 32511，不创建 TUN、不接管默认路由） |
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

## 公网认证代理（HTTP + SOCKS5）

固件集成独立 LuCI 插件「服务 → 公网认证代理」，基于 3proxy 1.0.5，提供多账号用户名/密码认证，并支持公网 IPv4 与 Cloudflare Tunnel 双入口。

- 默认关闭服务和公网防火墙入口；必须先在 LuCI 中创建账号，密码至少 12 位。运行时使用 3proxy_crypt 为每个账号生成独立随机盐的 BLAKE2b 密码哈希，不把明文密码写入 3proxy 用户文件；LuCI 的 UCI 配置仅允许 root 读取。
- HTTP 代理与 SOCKS5 可分别启用、设置端口；所有服务均要求账号密码认证。
- 公网 IPv4 入口强制使用 TLS，需配置与代理域名匹配的证书和私钥；HTTP 客户端使用 HTTPS Proxy。公网 SOCKS5 使用 TLS 包装，客户端必须支持 SOCKS5-over-TLS。
- Cloudflare Tunnel 通过本机回环地址接入，不开放 WAN 端口。Cloudflare Zero Trust 远程托管 Tunnel 需要配置两个 TCP Public Hostname：HTTP 指向 `tcp://127.0.0.1:13128`，SOCKS5 指向 `tcp://127.0.0.1:11080`。
- 外部客户端需安装 `cloudflared` 并运行 `cloudflared access tcp --hostname 代理域名 --url 127.0.0.1:本地端口`，然后将 HTTP/SOCKS5 客户端指向对应的本地端口；Cloudflare Access 与代理账号密码为两层独立认证。
- 代理 ACL 默认拒绝访问回环、私有网段、链路本地和唯一本地 IPv6 地址，避免把公网代理变成访问内网的跳板。
- 如果 OpenWrt 位于爱快 LAN 后方，公网 IPv4 入口还需要在爱快上把代理 TCP 端口转发到 OpenWrt；Cloudflare Tunnel 使用出站连接，不需要开放入站端口。

**说明：** 这是供远程客户端显式配置使用的认证转发代理（forward proxy），不是远端设备无感知的透明拦截。远端设备若要无感知接管流量，需要另行部署 VPN/客户端路由方案。

## 编译方式

1. 打开本仓库的 **Actions**。
2. 选择 **编译 OpenWrt x86_64 512MB**。
3. 点击 **Run workflow**。
4. 等待任务完成。
5. 固件成功后打开 **Releases** 下载固件、插件 IPK 和 SHA256 校验文件。WARP-MASQUE 已作为固件内置软件包构建（源码固定到提交 `e59718d92e6fddd81d397ae05c9d067738ad1a5a`），首次使用需在 LuCI「服务 → WARP MASQUE」页面主动完成设备注册。AirPlay2 依赖 Shairport Sync OpenSSL 变体及 ALSA。OpenRung IPK 由单独的 **编译 OpenRung 插件 IPK** 工作流构建并发布。

也支持向 main 分支推送工作流、配置或脚本变更后自动触发编译。

## 512MB 空间说明

工作流将 x86_64 根文件系统分区参数设为 512MB。它表示固件根文件系统/可写空间的规划值，不是设备 RAM 大小，也不意味着压缩后的固件文件只有 512MB。实际可用空间会受镜像格式、文件系统元数据、内核和已安装软件包占用影响。

建议设备至少具备 1GB RAM；如果要运行较多代理核心、DNS 服务和规则库，建议使用更充足的存储空间。

## Passwall 版本核验

Passwall 固定使用上游 **25.4.1**，节点列表默认显示服务器 IP（域名通过路由器 DNS 解析），不跟随上游 `main` 自动升级：

- LuCI 主程序提交：[`0799261a542e55bb4bbf6dac85803e22e344f7a2`](https://github.com/Openwrt-Passwall/openwrt-passwall/commit/0799261a542e55bb4bbf6dac85803e22e344f7a2)
- 配套核心依赖提交：[`cd668cd468db68a6e5aad6d32f19ff7bd73a59e2`](https://github.com/Openwrt-Passwall/openwrt-passwall-packages/commit/cd668cd468db68a6e5aad6d32f19ff7bd73a59e2)

工作流会核验 LuCI Makefile 中的 `PKG_VERSION:=25.4.1`，并核对两个源码提交 SHA。任何版本或提交不匹配都会停止构建，避免意外编译成新版。节点域名无法解析时仍显示原始域名和端口。

## 手动触发参数

工作流支持选择 OpenWrt 源码版本、是否清理缓存，以及是否发布 Release。默认使用 OpenWrt 24.10.3，并在成功后发布。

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
