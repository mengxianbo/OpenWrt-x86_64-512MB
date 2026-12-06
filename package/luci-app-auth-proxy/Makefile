include $(TOPDIR)/rules.mk

PKG_NAME:=luci-app-auth-proxy
PKG_VERSION:=1.0.0
PKG_RELEASE:=1
PKGARCH:=all

include $(INCLUDE_DIR)/package.mk

define Package/luci-app-auth-proxy
  SECTION:=luci
  CATEGORY:=LuCI
  SUBMENU:=3. Applications
  TITLE:=公网认证代理管理
  DEPENDS:=+3proxy +cloudflared +luci-base +rpcd
endef

define Package/luci-app-auth-proxy/description
  LuCI management for an authenticated public HTTP and SOCKS5 proxy with
  direct IPv4 and Cloudflare Tunnel ingress.
endef

define Package/luci-app-auth-proxy/conffiles
/etc/config/auth-proxy
endef

define Package/luci-app-auth-proxy/install
	$(INSTALL_DIR) $(1)/etc/config $(1)/etc/init.d $(1)/etc/auth-proxy
	$(INSTALL_CONF) ./files/etc/config/auth-proxy $(1)/etc/config/auth-proxy
	$(INSTALL_BIN) ./files/etc/init.d/auth-proxy $(1)/etc/init.d/auth-proxy
	$(INSTALL_DIR) $(1)/usr/libexec
	$(INSTALL_BIN) ./files/usr/libexec/auth-proxy-check $(1)/usr/libexec/auth-proxy-check
	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/controller
	$(INSTALL_DATA) ./files/usr/lib/lua/luci/controller/auth_proxy.lua $(1)/usr/lib/lua/luci/controller/auth_proxy.lua
	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/model/cbi
	$(INSTALL_DATA) ./files/usr/lib/lua/luci/model/cbi/auth_proxy.lua $(1)/usr/lib/lua/luci/model/cbi/auth_proxy.lua
	$(INSTALL_DIR) $(1)/usr/share/rpcd/acl.d $(1)/usr/share/luci/menu.d
	$(INSTALL_DATA) ./files/usr/share/rpcd/acl.d/luci-app-auth-proxy.json $(1)/usr/share/rpcd/acl.d/luci-app-auth-proxy.json
	$(INSTALL_DATA) ./files/usr/share/luci/menu.d/luci-app-auth-proxy.json $(1)/usr/share/luci/menu.d/luci-app-auth-proxy.json
	$(INSTALL_DIR) $(1)/usr/share/licenses/luci-app-auth-proxy
	$(INSTALL_DATA) ./files/usr/share/licenses/luci-app-auth-proxy/NOTICE $(1)/usr/share/licenses/luci-app-auth-proxy/NOTICE
endef

$(eval $(call BuildPackage,luci-app-auth-proxy))
