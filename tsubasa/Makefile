# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
#
# Prebuilt upstream release binaries (static, CGO-free). Upstream needs
# Go 1.27.5+ to build from source, which OpenWrt feeds do not ship yet,
# so this package repackages the official linux amd64/arm64 archives and
# verifies them against the release SHA256SUMS values pinned below.
include $(TOPDIR)/rules.mk

PKG_NAME:=tsubasa
PKG_VERSION:=314.03
PKG_RELEASE:=1

ifeq ($(ARCH),x86_64)
  TSUBASA_ARCH:=amd64
  PKG_HASH:=231b2512a50da41e0e3c6f26368c56453a38921fe8f68f9568b92ade9218e4a0
else ifeq ($(ARCH),aarch64)
  TSUBASA_ARCH:=arm64
  PKG_HASH:=5d8a8c819e7cb91ed290dddc67f0c2467b49c99c3f8c47595374fd7d4e92a57d
endif

PKG_SOURCE:=tsubasa-$(PKG_VERSION)-linux-$(TSUBASA_ARCH).tar.gz
PKG_SOURCE_URL:=https://github.com/AFK-in-RL/tsubasa/releases/download/v$(PKG_VERSION)/
PKG_BUILD_DIR:=$(BUILD_DIR)/$(PKG_NAME)-$(PKG_VERSION)

PKG_LICENSE:=PolyForm-Noncommercial-1.0.0
PKG_LICENSE_FILES:=LICENSE NOTICE THIRD-PARTY-LICENSES.txt
PKG_MAINTAINER:=AFK-in-RL (upstream), OpenWrt packaging by Chow's Muse

include $(INCLUDE_DIR)/package.mk

define Package/tsubasa
  SECTION:=net
  CATEGORY:=Network
  SUBMENU:=VPN
  TITLE:=Tsubasa UDP tunnel / VPN for bad network paths (tsubasa-tun)
  URL:=https://github.com/AFK-in-RL/tsubasa
  DEPENDS:=+kmod-tun +ip-full
endef

define Package/tsubasa/description
  Tsubasa carries IP traffic over links that lose, reorder or drop UDP
  packets, rebuilding lost packets with forward error correction and
  spreading a session over several routes. This package installs the
  tsubasa-tun full-IP VPN program (client and server modes). Use it with
  luci-app-tsubasa for a web UI, or run it by hand.
  Noncommercial use only (PolyForm Noncommercial License).
endef

define Build/Prepare
	@if [ -z "$(TSUBASA_ARCH)" ]; then \
		echo "tsubasa: no prebuilt upstream binary for ARCH=$(ARCH) (only x86_64 and aarch64)"; \
		exit 1; \
	fi
	mkdir -p $(PKG_BUILD_DIR)
	$(TAR) -xzf $(DL_DIR)/$(PKG_SOURCE) -C $(PKG_BUILD_DIR) --strip-components=1
endef

define Build/Compile
endef

define Package/tsubasa/install
	$(INSTALL_DIR) $(1)/usr/bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/tsubasa-tun $(1)/usr/bin/tsubasa-tun
	$(INSTALL_DIR) $(1)/usr/share/doc/tsubasa
	$(INSTALL_DATA) $(PKG_BUILD_DIR)/LICENSE $(1)/usr/share/doc/tsubasa/
	$(INSTALL_DATA) $(PKG_BUILD_DIR)/NOTICE $(1)/usr/share/doc/tsubasa/
	$(INSTALL_DATA) $(PKG_BUILD_DIR)/THIRD-PARTY-LICENSES.txt $(1)/usr/share/doc/tsubasa/
endef

$(eval $(call BuildPackage,tsubasa))
