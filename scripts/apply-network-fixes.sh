#!/bin/sh
# Apply first-boot network defaults for the OpenWrt 24.10.3 baseline.
set -eu

UCI_DEFAULTS="package/base-files/files/etc/uci-defaults"
mkdir -p "$UCI_DEFAULTS"

# dnsmasq-full is the only supported dnsmasq variant for this image.
grep -q '^CONFIG_PACKAGE_dnsmasq-full=y$' .config || {
    echo "::error::dnsmasq-full is not selected"
    exit 1
}
if grep -q '^CONFIG_PACKAGE_dnsmasq=y$' .config; then
    echo "::error::conflicting dnsmasq package is selected"
    exit 1
fi

cat > "$UCI_DEFAULTS/94-dnsmasq-stable-defaults" <<'EOF'
#!/bin/sh
set -eu

# Keep dnsmasq as the LAN DNS listener on port 53 and use the WAN DHCP
# resolver file. Do not hard-wire MosDNS here: MosDNS may be stopped or
# listening on a different port during first boot.
DNSMASQ_SECTION="$(uci -q show dhcp | sed -n 's/^dhcp\.\(@dnsmasq\[[0-9][0-9]*\]\)=dnsmasq$/\1/p' | head -n 1)"
if [ -z "$DNSMASQ_SECTION" ]; then
    DNSMASQ_SECTION="$(uci add dhcp dnsmasq)"
fi

uci set "dhcp.$DNSMASQ_SECTION.port=53"
uci set "dhcp.$DNSMASQ_SECTION.noresolv=0"
uci set "dhcp.$DNSMASQ_SECTION.resolvfile=/tmp/resolv.conf.d/resolv.conf.auto"
uci set "dhcp.$DNSMASQ_SECTION.domainneeded=1"
uci set "dhcp.$DNSMASQ_SECTION.boguspriv=1"
uci set "dhcp.$DNSMASQ_SECTION.localservice=1"
uci set "dhcp.$DNSMASQ_SECTION.cachesize=1000"
uci commit dhcp

[ -x /etc/init.d/dnsmasq ] && /etc/init.d/dnsmasq enable
logger -t dnsmasq "DNS listener configured on port 53; upstream resolver file enabled"
exit 0
EOF
chmod 0755 "$UCI_DEFAULTS/94-dnsmasq-stable-defaults"

# Allow WAN-zone clients to reach hosts in the LAN zone on all ports and
# protocols. This does NOT allow WAN access to services on the router itself.
cat > "$UCI_DEFAULTS/95-wan-to-lan-all-ports" <<'EOF'
#!/bin/sh
set -eu

has_zone() {
    uci -q show firewall | grep -Fq ".name='$1'"
}
if ! has_zone wan || ! has_zone lan; then
    logger -t firewall "WAN-to-LAN forwarding skipped: WAN or LAN zone is missing"
    exit 0
fi

uci -q delete firewall.wan_to_lan 2>/dev/null || true
uci set firewall.wan_to_lan=forwarding
uci set firewall.wan_to_lan.src='wan'
uci set firewall.wan_to_lan.dest='lan'
uci commit firewall
logger -t firewall "WAN-to-LAN forwarding enabled for all LAN hosts, ports and protocols"
exit 0
EOF
chmod 0755 "$UCI_DEFAULTS/95-wan-to-lan-all-ports"

# Keep HTTP 80 available without an HTTP->HTTPS redirect; preserve HTTPS 443
# and the existing certificates. The WAN router-input policy is unchanged.
cat > "$UCI_DEFAULTS/97-nginx-lan-http-no-redirect" <<'EOF'
#!/bin/sh
set -eu

[ -x /usr/sbin/nginx ] || exit 0
uci -q get nginx._lan >/dev/null 2>&1 || {
    logger -t nginx "HTTP listener setup skipped: nginx._lan section is missing"
    exit 0
}

uci -q delete nginx._redirect2ssl 2>/dev/null || true

if ! uci -q get nginx._lan.listen 2>/dev/null | grep -Fqx '80 default_server'; then
    uci add_list nginx._lan.listen='80 default_server'
fi
if ! uci -q get nginx._lan.listen 2>/dev/null | grep -Fqx '[::]:80 default_server'; then
    uci add_list nginx._lan.listen='[::]:80 default_server'
fi

uci commit nginx
if /usr/sbin/nginx -t >/dev/null 2>&1; then
    /etc/init.d/nginx reload >/dev/null 2>&1 || true
else
    logger -t nginx "Nginx config test failed after HTTP listener update"
fi
exit 0
EOF
chmod 0755 "$UCI_DEFAULTS/97-nginx-lan-http-no-redirect"

# Build-time guard: ensure all first-boot scripts are included in the rootfs.
for f in 94-dnsmasq-stable-defaults 95-wan-to-lan-all-ports 97-nginx-lan-http-no-redirect; do
    test -s "$UCI_DEFAULTS/$f"
    sh -n "$UCI_DEFAULTS/$f"
done
grep -Fq "dest='lan'" "$UCI_DEFAULTS/95-wan-to-lan-all-ports"
grep -Fq 'nginx._redirect2ssl' "$UCI_DEFAULTS/97-nginx-lan-http-no-redirect"
grep -Fq 'resolv.conf.auto' "$UCI_DEFAULTS/94-dnsmasq-stable-defaults"
echo "WAN-to-LAN, dnsmasq and HTTP-no-redirect first-boot scripts verified"
