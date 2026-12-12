#!/bin/sh

set -eu

ARCH=$(uname -m)
KWI_VERSION=0.2.0
GHOSTTY_VERSION=1.1.0

if pacman -Q kwi >/dev/null 2>&1; then
	VERSION=$(pacman -Q kwi | awk '{print $2; exit}')
else
	# Arch Linux ARM does not have libghostty-vt or Kwi yet, so build them
	# from source here. Run everything in a subshell so the temporary build
	# directory does not become the working directory for quick-sharun.
	VERSION="$KWI_VERSION-1"
	(
		BUILD_DIR=$(mktemp -d)
		trap 'rm -rf "$BUILD_DIR"' EXIT
		cd "$BUILD_DIR"

		echo "Building libghostty-vt $GHOSTTY_VERSION..."
		curl -fL -o ghostty.tar.gz \
			"https://release.files.ghostty.org/libghostty-vt/$GHOSTTY_VERSION/libghostty-vt-$GHOSTTY_VERSION.tar.gz"
		curl -fL -o ghostty-deps.tar.gz \
			"https://release.files.ghostty.org/libghostty-vt/$GHOSTTY_VERSION/libghostty-vt-$GHOSTTY_VERSION-deps.tar.gz"
		tar -xzf ghostty.tar.gz
		tar -xzf ghostty-deps.tar.gz

		(
			cd "libghostty-vt-$GHOSTTY_VERSION"

			ZIG_VERSION=$(sed -n 's/.*minimum_zig_version = "\([^"]*\)".*/\1/p' build.zig.zon | head -n1)
			CURRENT_ZIG=$(zig version 2>/dev/null || true)
			case "$CURRENT_ZIG" in
				"${ZIG_VERSION%.*}"|"${ZIG_VERSION%.*}".*) ;;
				*)
					echo "Installing Zig $ZIG_VERSION..."
					mkdir -p /usr/local/bin
					curl -fL -o /tmp/zig.tar.xz \
						"https://ziglang.org/download/$ZIG_VERSION/zig-$ARCH-linux-$ZIG_VERSION.tar.xz"
					rm -rf "/opt/zig-$ARCH-linux-$ZIG_VERSION"
					tar -xJf /tmp/zig.tar.xz -C /opt
					ln -sf "/opt/zig-$ARCH-linux-$ZIG_VERSION/zig" /usr/local/bin/zig
					rm -f /tmp/zig.tar.xz
					;;
			esac

			DESTDIR=build zig build \
				--summary all \
				--prefix /usr \
				--system "../libghostty-vt-$GHOSTTY_VERSION-deps" \
				-fsys=highway \
				-fsys=simdutf \
				-Doptimize=ReleaseFast \
				-Dcpu=baseline \
				-Dversion-string="$GHOSTTY_VERSION"
		)
		cp -a "libghostty-vt-$GHOSTTY_VERSION/build/usr/." /usr/

		echo "Building Kwi $KWI_VERSION..."
		curl -fL -o kwi.tar.xz \
			"https://download.kde.org/stable/kwi/$KWI_VERSION/kwi-$KWI_VERSION.tar.xz"
		tar -xJf kwi.tar.xz
		(
			cd "kwi-$KWI_VERSION"
			# The Ghostty package version string confuses CMake's version check
			sed -i 's|find_package(Ghostty [0-9.]* REQUIRED)|find_package(Ghostty REQUIRED)|' CMakeLists.txt
			cmake -B build -S . \
				-DCMAKE_BUILD_TYPE=Release \
				-DCMAKE_INSTALL_PREFIX=/usr \
				-DBUILD_TESTING=OFF
			cmake --build build --parallel "$(nproc)"
			cmake --install build
		)
		ldconfig
	)
fi

export ARCH VERSION
export OUTPATH=./dist
export ADD_HOOKS="self-updater.hook"
export UPINFO="gh-releases-zsync|${GITHUB_REPOSITORY%/*}|${GITHUB_REPOSITORY#*/}|latest|*$ARCH.AppImage.zsync"
export ICON=/usr/share/icons/hicolor/scalable/apps/org.kde.kwi.svg
export DESKTOP=/usr/share/applications/org.kde.kwi.desktop
export DEPLOY_KF=1

# Deploy dependencies
quick-sharun /usr/bin/kwi /usr/share/kwi

# Kwi's notification definitions (non-executable, so copy them manually)
mkdir -p ./AppDir/share/knotifications6
cp -v /usr/share/knotifications6/kwi.notifyrc ./AppDir/share/knotifications6/

# Turn AppDir into AppImage
quick-sharun --make-appimage

# Test the app for 12 seconds, if the test fails due to the app
# having issues running in the CI use --simple-test instead
quick-sharun --test ./dist/*.AppImage
