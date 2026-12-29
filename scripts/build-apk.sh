#!/bin/sh
# Build .apk packages for OpenWrt 25.12+ (apk package manager).
# OpenWrt 24.10 and older use .ipk instead; see scripts/build-ipk.sh.
# Usage:
#   APK_BIN=/path/to/apk CORE_X64=/path/to/tsubasa-tun-amd64 \
#   CORE_ARM64=/path/to/tsubasa-tun-arm64 scripts/build-apk.sh [outdir]
# APK_BIN must be apk-tools 3.x (apk mkpkg, ADB format), e.g. the static
# binary from Alpine's apk-tools-static package.
set -eu
cd "$(dirname "$0")/.."
OUT="${1:-dist}"
VERSION="313.70"
PKGREL="1"
APK="${APK_BIN:-apk}"
mkdir -p "$OUT"
OUT_ABS="$(cd "$OUT" && pwd)"

make_apk() {
	# $1 package  $2 arch  $3 data-dir  $4 depends  $5 description  $6 postinst(optional)
	pkg="$1"; arch="$2"; data="$3"; depends="$4"; desc="$5"; postinst="${6:-}"
	outname="${7:-${pkg}-${VERSION}-r${PKGREL}.apk}"
	out="$OUT_ABS/$outname"
	set -- "$APK" mkpkg \
		--info "name:$pkg" \
		--info "version:${VERSION}-r${PKGREL}" \
		--info "arch:$arch" \
		--info "description:$desc" \
		--info "license:PolyForm-Noncommercial-1.0.0" \
		--info "maintainer:Chow's Muse" \
		--info "url:https://github.com/mirorr404/openwrt-tsubasa" \
		--info "depends:$depends" \
		--files "$data" \
		--output "$out"
	if [ -n "$postinst" ]; then
		set -- "$@" --script "post-install:$postinst"
	fi
	"$@"
	echo "built $OUT/$outname"
}

# --- luci-app-tsubasa (noarch) ---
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
cat > "$stage/post-install" <<'EOF'
#!/bin/sh
[ -n "$IPKG_INSTROOT" ] || {
	chmod 600 /etc/config/tsubasa 2>/dev/null
	rm -f /tmp/luci-indexcache
	rm -rf /tmp/luci-modulecache/*
	/etc/init.d/rpcd reload 2>/dev/null
}
exit 0
EOF
make_apk luci-app-tsubasa noarch "$stage/data" \
	"libc luci-base kmod-tun ip-full curl ca-bundle" \
	"LuCI support for Tsubasa, a UDP tunnel/VPN for bad network paths" \
	"$stage/post-install"
rm -rf "$stage"

# --- tsubasa core (per arch, if binaries are provided) ---
# The arch is part of the package metadata; it is also appended to the
# release file name so both arches can sit side by side in one Release.
build_core() {
	arch="$1"; bin="$2"
	[ -n "$bin" ] && [ -f "$bin" ] || { echo "skip core $arch: no binary"; return 0; }
	stage="$(mktemp -d)"
	mkdir -p "$stage/data/usr/bin" "$stage/data/usr/share/doc/tsubasa"
	install -m 0755 "$bin" "$stage/data/usr/bin/tsubasa-tun"
	for f in LICENSE NOTICE THIRD-PARTY-LICENSES.txt; do
		[ -f "$(dirname "$bin")/$f" ] && cp "$(dirname "$bin")/$f" "$stage/data/usr/share/doc/tsubasa/"
	done
	make_apk tsubasa "$arch" "$stage/data" \
		"libc kmod-tun ip-full" \
		"Tsubasa UDP tunnel/VPN core (tsubasa-tun) for bad network paths" \
		"" "tsubasa-${VERSION}-r${PKGREL}-${arch}.apk"
	rm -rf "$stage"
}
build_core x86_64 "${CORE_X64:-}"
build_core aarch64_generic "${CORE_ARM64:-}"

ls -lh "$OUT"
