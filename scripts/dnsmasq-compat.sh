#!/bin/sh
# OpenWrt native dnsmasq environment detection and conservative recovery.
# This helper never rewrites a valid user DHCP/DNS configuration.
set -u

TAG="dnsmasq-compat"
log() { logger -t "$TAG" "$*" 2>/dev/null || true; }

detect_env() {
    local text vendor product
    text=""
    for f in /sys/class/dmi/id/sys_vendor /sys/class/dmi/id/product_name /sys/class/dmi/id/board_name; do
        [ -r "$f" ] && text="$text $(cat "$f" 2>/dev/null)"
    done
    text="$(printf '%s' "$text" | tr '[:upper:]' '[:lower:]')"

    if [ -e /run/.containerenv ] || [ -e /.dockerenv ] ||
       grep -Eqi '(lxc|docker|podman|containerd)' /proc/1/cgroup /proc/1/mountinfo 2>/dev/null; then
        case "$text $(cat /proc/1/mountinfo 2>/dev/null)" in
            *lxc*) echo "lxc" ;;
            *docker*|*containerd*) echo "docker-container" ;;
            *podman*) echo "podman-container" ;;
            *) echo "container" ;;
        esac
        return
    fi

    case "$text" in
        *proxmox*|*qemu*|*kvm*) echo "qemu-kvm-pve"; return ;;
        *vmware*) echo "vmware"; return ;;
        *virtualbox*|*innotek*) echo "virtualbox"; return ;;
        *microsoft*virtual*|*hyper-v*) echo "hyper-v"; return ;;
        *xen*) echo "xen"; return ;;
        *bochs*) echo "bochs"; return ;;
    esac

    if grep -Eqi '(^|[[:space:]])hypervisor([[:space:]]|$)' /proc/cpuinfo 2>/dev/null; then
        echo "virtual-machine"
    elif [ -d /sys/hypervisor ]; then
        echo "hypervisor"
    else
        echo "physical"
    fi
}

preflight() {
    env_name="$(detect_env)"
    printf '%s\\n' "$env_name" > /tmp/dnsmasq-env
    log "运行环境识别：$env_name"
    # Configuration is intentionally read-only: never create, restore, normalize,
    # commit, or overwrite /etc/config/dhcp in the compatibility layer.
    if [ -s /etc/config/dhcp ] && uci -q show dhcp >/dev/null 2>&1; then
        log "DHCP/DNS UCI 配置存在且可读取；保持原样"
    else
        log "DHCP/DNS UCI 配置缺失或不可读取；不自动写入，交由管理员检查"
    fi
    return 0
}

dns_health() {
    # Do not infer defaults or mutate UCI. If no dnsmasq section exists,
    # or the configured instance is disabled/custom-port, skip auto-restart.
    uci -q show dhcp 2>/dev/null | grep -q '=dnsmasq    # 自定义 DNS 端口由用户管理，不擅自改端口或探测错误端口。
    [ -z "$port" ] && port=53
    [ "$port" = "53" ] || return 2
    command -v nslookup >/dev/null 2>&1 || return 1
    nslookup localhost 127.0.0.1 >/dev/null 2>&1
}

diagnose() {
    if dns_health; then
        log "本机 127.0.0.1:53 DNS 响应正常"
    else
        rc=$?
        if [ "$rc" = "2" ]; then
            log "跳过默认 53 端口检测：DNS 已禁用或使用自定义端口"
            return 0
        fi
        log "本机 127.0.0.1:53 DNS 响应异常"
        return 1
    fi

    if [ -r /lib/functions/network.sh ]; then
        . /lib/functions/network.sh
        lan_addr=""
        network_get_ipaddr lan_addr lan 2>/dev/null || true
        if [ -n "$lan_addr" ]; then
            if nslookup localhost "$lan_addr" >/dev/null 2>&1; then
                log "LAN 地址 $lan_addr DNS 响应正常"
            else
                log "LAN 地址 $lan_addr DNS 响应异常"
            fi
        else
            log "LAN 尚无 IPv4 地址，跳过 LAN 地址 DNS 检测"
        fi
        lan6_addr=""
        network_get_ipaddr6 lan6_addr lan 2>/dev/null || true
        if [ -n "$lan6_addr" ]; then
            if nslookup localhost "$lan6_addr" >/dev/null 2>&1; then
                log "LAN IPv6 地址 DNS 响应正常"
            else
                log "LAN IPv6 地址 DNS 响应异常"
            fi
        else
            log "LAN 尚无 IPv6 地址，跳过 LAN IPv6 DNS 检测"
        fi
    fi

    if nslookup -type=A openwrt.org 127.0.0.1 >/dev/null 2>&1; then
        log "上游 DNS IPv4 (A) 查询正常"
    else
        log "上游 DNS IPv4 (A) 查询失败；不因此重启 dnsmasq，避免把 WAN 故障误判为服务故障"
    fi
    if nslookup -type=AAAA openwrt.org 127.0.0.1 >/dev/null 2>&1; then
        log "上游 DNS IPv6 (AAAA) 查询正常"
    else
        log "上游 DNS IPv6 (AAAA) 查询失败或当前网络未提供 IPv6"
    fi
    return 0
}

recover() {
    [ "$(dns_health; echo $?)" = "0" ] && return 0
    health_rc="$(dns_health; echo $?)"
    [ "$health_rc" = "2" ] && return 0

    now="$(date +%s 2>/dev/null || echo 0)"
    last="$(cat /tmp/dnsmasq-compat.last-recovery 2>/dev/null || echo 0)"
    case "$now:$last" in *[!0-9:]*|'':*) last=0 ;; esac
    if [ "$now" -gt 0 ] && [ "$last" -gt 0 ] && [ $((now - last)) -lt 30 ]; then
        log "DNS 本地探测失败，但 30 秒内已尝试恢复，跳过重复重启"
        return 1
    fi
    printf '%s\n' "$now" > /tmp/dnsmasq-compat.last-recovery
    log "本地 DNS 健康检查失败，尝试通过原生 init 脚本恢复 dnsmasq"
    /etc/init.d/dnsmasq restart >/dev/null 2>&1 || /etc/init.d/dnsmasq start >/dev/null 2>&1 || true
    sleep 2
    if dns_health; then
        log "dnsmasq 本地 DNS 检测恢复正常"
        return 0
    fi
    log "dnsmasq 已请求恢复，但本地 DNS 检测仍未通过；保留现场供诊断"
    return 1
}

case "${1:-preflight}" in
    detect) detect_env ;;
    preflight) preflight ;;
    health) dns_health ;;
    diagnose) diagnose ;;
    recover) recover ;;
    *) echo "Usage: $0 {detect|preflight|health|recover}" >&2; exit 2 ;;
esac
 || return 2
    disabled="$(uci -q get dhcp.@dnsmasq[0].disabled 2>/dev/null || echo 0)"
    port="$(uci -q get dhcp.@dnsmasq[0].port 2>/dev/null || echo 53)"
    [ "$disabled" = "1" ] && return 2
    [ "$port" = "0" ] && return 2
    # 自定义 DNS 端口由用户管理，不擅自改端口或探测错误端口。
    [ -z "$port" ] && port=53
    [ "$port" = "53" ] || return 2
    command -v nslookup >/dev/null 2>&1 || return 1
    nslookup localhost 127.0.0.1 >/dev/null 2>&1
}

diagnose() {
    if dns_health; then
        log "本机 127.0.0.1:53 DNS 响应正常"
    else
        rc=$?
        if [ "$rc" = "2" ]; then
            log "跳过默认 53 端口检测：DNS 已禁用或使用自定义端口"
            return 0
        fi
        log "本机 127.0.0.1:53 DNS 响应异常"
        return 1
    fi

    if [ -r /lib/functions/network.sh ]; then
        . /lib/functions/network.sh
        lan_addr=""
        network_get_ipaddr lan_addr lan 2>/dev/null || true
        if [ -n "$lan_addr" ]; then
            if nslookup localhost "$lan_addr" >/dev/null 2>&1; then
                log "LAN 地址 $lan_addr DNS 响应正常"
            else
                log "LAN 地址 $lan_addr DNS 响应异常"
            fi
        else
            log "LAN 尚无 IPv4 地址，跳过 LAN 地址 DNS 检测"
        fi
        lan6_addr=""
        network_get_ipaddr6 lan6_addr lan 2>/dev/null || true
        if [ -n "$lan6_addr" ]; then
            if nslookup localhost "$lan6_addr" >/dev/null 2>&1; then
                log "LAN IPv6 地址 DNS 响应正常"
            else
                log "LAN IPv6 地址 DNS 响应异常"
            fi
        else
            log "LAN 尚无 IPv6 地址，跳过 LAN IPv6 DNS 检测"
        fi
    fi

    if nslookup -type=A openwrt.org 127.0.0.1 >/dev/null 2>&1; then
        log "上游 DNS IPv4 (A) 查询正常"
    else
        log "上游 DNS IPv4 (A) 查询失败；不因此重启 dnsmasq，避免把 WAN 故障误判为服务故障"
    fi
    if nslookup -type=AAAA openwrt.org 127.0.0.1 >/dev/null 2>&1; then
        log "上游 DNS IPv6 (AAAA) 查询正常"
    else
        log "上游 DNS IPv6 (AAAA) 查询失败或当前网络未提供 IPv6"
    fi
    return 0
}

recover() {
    [ "$(dns_health; echo $?)" = "0" ] && return 0
    health_rc="$(dns_health; echo $?)"
    [ "$health_rc" = "2" ] && return 0

    now="$(date +%s 2>/dev/null || echo 0)"
    last="$(cat /tmp/dnsmasq-compat.last-recovery 2>/dev/null || echo 0)"
    case "$now:$last" in *[!0-9:]*|'':*) last=0 ;; esac
    if [ "$now" -gt 0 ] && [ "$last" -gt 0 ] && [ $((now - last)) -lt 30 ]; then
        log "DNS 本地探测失败，但 30 秒内已尝试恢复，跳过重复重启"
        return 1
    fi
    printf '%s\n' "$now" > /tmp/dnsmasq-compat.last-recovery
    log "本地 DNS 健康检查失败，尝试通过原生 init 脚本恢复 dnsmasq"
    /etc/init.d/dnsmasq restart >/dev/null 2>&1 || /etc/init.d/dnsmasq start >/dev/null 2>&1 || true
    sleep 2
    if dns_health; then
        log "dnsmasq 本地 DNS 检测恢复正常"
        return 0
    fi
    log "dnsmasq 已请求恢复，但本地 DNS 检测仍未通过；保留现场供诊断"
    return 1
}

case "${1:-preflight}" in
    detect) detect_env ;;
    preflight) preflight ;;
    health) dns_health ;;
    diagnose) diagnose ;;
    recover) recover ;;
    *) echo "Usage: $0 {detect|preflight|health|recover}" >&2; exit 2 ;;
esac
