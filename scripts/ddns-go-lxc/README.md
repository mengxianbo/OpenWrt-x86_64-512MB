# DDNS-GO for LXC (x86_64)

此包供 Proxmox VE 中现有的 Debian/Ubuntu x86_64 LXC 容器使用。它不会把 DDNS-GO 安装进 OpenWrt 固件根文件系统；固件本身继续保留 Lucky。

## 安装

1. 将压缩包传入现有 LXC 容器并解压。
2. 在解压目录以 root 执行：

   `bash ./install-ddns-go-lxc.sh`

3. 浏览器打开 `http://<LXC_IP>:9876`，完成 DDNS-GO 首次配置。

## 替换行为

- 停止并禁用容器内可识别的 Lucky systemd 服务。
- 将 Lucky 可执行文件及服务单元备份到 `/var/backups/lucky-to-ddns-go/<时间戳>/`，再移出原位置。
- 不删除 Lucky 配置/数据目录，方便回滚或取回原设置。
- 安装官方 DDNS-GO Linux x86_64 发行版，创建 `ddns-go.service` 并设置开机自启。
- 不修改 OpenWrt 固件中的 Lucky，也不修改 Proxmox 宿主机。

## 管理

- 状态：`systemctl status ddns-go`
- 日志：`journalctl -u ddns-go -f`
- 重启：`systemctl restart ddns-go`
- 停止：`systemctl stop ddns-go`

配置保存在 `/var/lib/ddns-go/ddns_go_config.yaml`。DDNS-GO 首次启动后请在网页配置 DNS 服务商、域名和 IP 获取方式。
