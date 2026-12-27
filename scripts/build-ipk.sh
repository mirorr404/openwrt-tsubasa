#!/bin/sh
# Build .ipk files without a full OpenWrt buildroot.
# Usage:
#   CORE_X64=/path/to/tsubasa-tun-amd64 CORE_ARM64=/path/to/tsubasa-tun-arm64 \
#     scripts/build-ipk.sh [outdir]
# Core binaries are the official upstream release binaries
# (https://github.com/AFK-in-RL/tsubasa/releases), version 313.05.
set -eu
cd "$(dirname "$0")/.."
OUT="${1:-dist}"
VERSION="313.05"
PKGREL="1"
mkdir -p "$OUT"

make_ipk() {
	# $1 package  $2 architecture  $3 data-dir  $4 depends  $5 description
	pkg="$1"; arch="$2"; data="$3"; depends="$4"; desc="$5"
	work="$(mktemp -d)"
	mkdir -p "$work/control"
	cat > "$work/control/control" <<EOF
Package: $pkg
Version: $VERSION-$PKGREL
Architecture: $arch
Maintainer: Chow's Muse
Section: net
Priority: optional
Depends: $depends
License: PolyForm-Noncommercial-1.0.0
Description: $desc
EOF
	if [ -f "$data/../conffiles" ]; then
		cp "$data/../conffiles" "$work/control/conffiles"
	fi
	if [ -f "$data/../postinst" ]; then
		cp "$data/../postinst" "$work/control/postinst"
		chmod 755 "$work/control/postinst"
	fi
	echo "2.0" > "$work/debian-binary"
	# Normalize permissions (build host umask must not leak into the ipk);
	# the UCI config holds a password and stays 600.
	find "$data" -type d -exec chmod 755 {} +
	find "$data" -type f -exec chmod a+r {} +
	[ -f "$data/etc/config/tsubasa" ] && chmod 600 "$data/etc/config/tsubasa"
	(cd "$data" && tar --owner=0 --group=0 --numeric-owner -czf "$work/data.tar.gz" .)
	(cd "$work/control" && tar -czf "$work/control.tar.gz" .)
	(cd "$work" && tar -czf "$OLDPWD/$OUT/${pkg}_${VERSION}-${PKGREL}_${arch}.ipk" ./debian-binary ./data.tar.gz ./control.tar.gz 2>/dev/null || \
	 tar -czf "$OUT/${pkg}_${VERSION}-${PKGREL}_${arch}.ipk" ./debian-binary ./data.tar.gz ./control.tar.gz)
	rm -rf "$work"
	echo "built $OUT/${pkg}_${VERSION}-${PKGREL}_${arch}.ipk"
}

# --- luci-app-tsubasa (all) ---
stage="$(mktemp -d)"
mkdir -p "$stage/data"
cp -r luci-app-tsubasa/root/. "$stage/data/"
mkdir -p "$stage/data/www/luci-static/resources/view"
cp luci-app-tsubasa/htdocs/luci-static/resources/view/tsubasa.js \
   "$stage/data/www/luci-static/resources/view/"
chmod 755 "$stage/data/etc/init.d/tsubasa" \
          "$stage/data/usr/libexec/tsubasa-run" \
          "$stage/data/usr/libexec/tsubasa-ctl" \
          "$stage/data/etc/uci-defaults/99_luci-app-tsubasa"
chmod 600 "$stage/data/etc/config/tsubasa"
echo "/etc/config/tsubasa" > "$stage/conffiles"
cat > "$stage/postinst" <<'EOF'
#!/bin/sh
[ -n "$IPKG_INSTROOT" ] || {
	chmod 600 /etc/config/tsubasa 2>/dev/null
	rm -f /tmp/luci-indexcache
	rm -rf /tmp/luci-modulecache/*
	/etc/init.d/rpcd reload 2>/dev/null
}
exit 0
EOF
make_ipk luci-app-tsubasa all "$stage/data" \
	"libc, luci-base, kmod-tun, ip-full, curl, ca-bundle" \
	"LuCI support for Tsubasa, a UDP tunnel/VPN for bad network paths"
rm -rf "$stage"

# --- tsubasa core (per arch, if binaries are provided) ---
build_core() {
	arch="$1"; bin="$2"
	[ -n "$bin" ] && [ -f "$bin" ] || { echo "skip core $arch: no binary"; return 0; }
	stage="$(mktemp -d)"
	mkdir -p "$stage/data/usr/bin" "$stage/data/usr/share/doc/tsubasa"
	install -m 0755 "$bin" "$stage/data/usr/bin/tsubasa-tun"
	for f in LICENSE NOTICE THIRD-PARTY-LICENSES.txt; do
		[ -f "$(dirname "$bin")/$f" ] && cp "$(dirname "$bin")/$f" "$stage/data/usr/share/doc/tsubasa/"
	done
	make_ipk tsubasa "$arch" "$stage/data" \
		"libc, kmod-tun, ip-full" \
		"Tsubasa UDP tunnel/VPN core (tsubasa-tun) for bad network paths"
	rm -rf "$stage"
}
build_core x86_64 "${CORE_X64:-}"
build_core aarch64_generic "${CORE_ARM64:-}"

# --- yamabiko client (per arch): TCP stream mode + LAN gateway ---
# Binaries come from YAMABIKO_X64/YAMABIKO_ARM64, or are downloaded
# from the official yamabiko release of the same version.
build_yamabiko() {
	arch="$1"; bin="$2"
	[ -n "$bin" ] && [ -f "$bin" ] || { echo "skip yamabiko $arch: no binary"; return 0; }
	stage="$(mktemp -d)"
	mkdir -p "$stage/data/usr/bin" "$stage/data/usr/share/doc/yamabiko"
	install -m 0755 "$bin" "$stage/data/usr/bin/yamabiko"
	for f in LICENSE NOTICE THIRD-PARTY-LICENSES.txt; do
		if [ -f "$(dirname "$bin")/$f" ]; then
			cp "$(dirname "$bin")/$f" "$stage/data/usr/share/doc/yamabiko/"
		elif [ -f "$bin.$f" ]; then
			cp "$bin.$f" "$stage/data/usr/share/doc/yamabiko/$f"
		fi
	done
	make_ipk yamabiko "$arch" "$stage/data" \
		"libc, kmod-tun, ip-full, iptables-nft, curl, ca-bundle" \
		"Yamabiko VPN client for tsubasa: TCP stream mode, split routing, LAN gateway"
	rm -rf "$stage"
}
if [ -z "${YAMABIKO_X64:-}" ] || [ -z "${YAMABIKO_ARM64:-}" ]; then
	yamabiko_bins="$(sh scripts/fetch-yamabiko.sh "$VERSION" "$(mktemp -d)/yamabiko")"
	YAMABIKO_X64="$(echo "$yamabiko_bins" | sed -n 1p)"
	YAMABIKO_ARM64="$(echo "$yamabiko_bins" | sed -n 2p)"
fi
build_yamabiko x86_64 "$YAMABIKO_X64"
build_yamabiko aarch64_generic "$YAMABIKO_ARM64"
ls -lh "$OUT"
