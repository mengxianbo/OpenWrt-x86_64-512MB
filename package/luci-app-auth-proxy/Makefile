include $(TOPDIR)/rules.mk

LUCI_TITLE:=公网认证代理管理
LUCI_DEPENDS:=+3proxy +cloudflared
LUCI_PKGARCH:=all
PKG_NAME:=luci-app-auth-proxy
PKG_VERSION:=1.0.0
PKG_RELEASE:=1

include $(TOPDIR)/feeds/luci/luci.mk

# call BuildPackage - OpenWrt buildroot signature
