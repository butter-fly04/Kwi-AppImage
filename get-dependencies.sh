#!/bin/sh

set -eu

ARCH=$(uname -m)

echo "Installing package dependencies..."
echo "---------------------------------------------------------------"
pacman -Syu --noconfirm \
	breeze                  \
	breeze-icons            \
	highway                 \
	kcolorscheme            \
	kconfig                 \
	kconfigwidgets          \
	kcoreaddons             \
	kdbusaddons             \
	kguiaddons              \
	ki18n                   \
	kiconthemes             \
	kio                     \
	kirigami                \
	kirigami-addons         \
	kirigami-app-components \
	knotifications          \
	kparts                  \
	kpty                    \
	kvantum                 \
	kwidgetsaddons          \
	kwindowsystem           \
	kxmlgui                 \
	lxqt-qtplugin           \
	qqc2-desktop-style      \
	qt6-base                \
	qt6-declarative         \
	qt6-svg                 \
	qt6ct                   \
	simdutf

if [ "$ARCH" = "x86_64" ]; then
	# Kwi and libghostty-vt are only packaged for x86_64 so far
	pacman -S --needed --noconfirm kwi libghostty-vt
else
	# libghostty-vt and Kwi are built from source in make-appimage.sh
	pacman -S --needed --noconfirm \
		base-devel          \
		cmake               \
		curl                \
		extra-cmake-modules \
		ninja               \
		qt6-shadertools     \
		zig
fi

echo "Installing debloated packages..."
echo "---------------------------------------------------------------"
get-debloated-pkgs --add-common --prefer-nano kiconthemes-mini
