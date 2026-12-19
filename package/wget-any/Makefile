include $(TOPDIR)/rules.mk

PKG_NAME:=wget-any
PKG_VERSION:=1
PKG_RELEASE:=1
PKG_FLAGS:=nonshared

include $(INCLUDE_DIR)/package.mk

define Package/wget-any
  SECTION:=utils
  CATEGORY:=Utilities
  TITLE:=Compatibility metapackage for wget-any
  DEPENDS:=+wget-ssl
endef

define Package/wget-any/description
 Compatibility metapackage satisfying packages that declare wget-any.
 It installs the OpenWrt wget-ssl implementation without changing upstream packages.
endef

define Build/Compile
endef

define Package/wget-any/install
endef

$(eval $(call BuildPackage,wget-any))
