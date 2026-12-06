include $(TOPDIR)/rules.mk

PKG_NAME:=3proxy
PKG_VERSION:=1.0.5
PKG_RELEASE:=1
PKG_SOURCE_PROTO:=git
PKG_SOURCE_URL:=https://github.com/3proxy/3proxy.git
PKG_SOURCE_VERSION:=5e5b24a3f6d8652332aace332e8fca5bd4ad0552
PKG_SOURCE_DATE:=2026-12-05
PKG_SOURCE_SUBDIR:=$(PKG_NAME)-$(PKG_VERSION)
PKG_SOURCE:=$(PKG_NAME)-$(PKG_VERSION).tar.gz
PKG_MIRROR_HASH:=skip
PKG_BUILD_DIR:=$(BUILD_DIR)/$(PKG_SOURCE_SUBDIR)
PKG_LICENSE:=LicenseRef-3proxy
PKG_LICENSE_FILES:=copying

include $(INCLUDE_DIR)/package.mk

define Package/3proxy
  SECTION:=net
  CATEGORY:=Network
  SUBMENU:=Web Servers/Proxies
  TITLE:=3proxy lightweight proxy server
  URL:=https://3proxy.org/
  DEPENDS:=+libpthread +libopenssl +libpcre2
endef

define Package/3proxy/description
  3proxy HTTP and SOCKS proxy server with strong username/password authentication.
endef

define Build/Configure
	$(CP) $(PKG_BUILD_DIR)/Makefile.Linux $(PKG_BUILD_DIR)/Makefile
endef

define Build/Compile
	+$(MAKE) -C $(PKG_BUILD_DIR) CC="$(TARGET_CC)" LN="$(TARGET_CC)" EXTRA_CFLAGS="$(TARGET_CPPFLAGS) $(TARGET_CFLAGS)" EXTRA_LDFLAGS="$(TARGET_LDFLAGS)" OPENSSL_CHECK=true -j1
endef

define Package/3proxy/install
	$(INSTALL_DIR) $(1)/usr/bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/3proxy $(1)/usr/bin/3proxy
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/3proxy_crypt $(1)/usr/bin/3proxy_crypt
	$(INSTALL_DIR) $(1)/usr/share/licenses/3proxy
	$(INSTALL_DATA) $(PKG_BUILD_DIR)/copying $(1)/usr/share/licenses/3proxy/COPYING
endef

$(eval $(call BuildPackage,3proxy))
