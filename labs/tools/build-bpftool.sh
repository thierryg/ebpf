#!/bin/sh
# build-bpftool.sh -- build a recent bpftool from source.
#
# Distribution packages of bpftool are sometimes old, or tied to a kernel
# flavor that is not installed (Ubuntu's linux-tools-$(uname -r)). Two methods:
#
#   ./build-bpftool.sh upstream [DIR]
#       Clone the official mirror github.com/libbpf/bpftool (with its libbpf
#       submodule) and build it. Recommended: independent of the kernel.
#
#   ./build-bpftool.sh ubuntu-kernel [DIR]
#       Download the source package of the RUNNING Ubuntu kernel with
#       "apt-get source" and build tools/bpf/bpftool from it (the method shown
#       in the slides with linux-oem-6.14). Needs deb-src entries in the APT
#       sources.
#
# DIR defaults to ./bpftool-build. The binary is left in DIR; install it with:
#   sudo install -m 755 <path>/bpftool /usr/local/sbin/bpftool
#
# Build dependencies (Debian/Ubuntu):
#   sudo apt install git build-essential clang llvm libelf-dev zlib1g-dev \
#        libcap-dev libbfd-dev   (libbfd-dev and libcap-dev are optional)

set -eu

method=${1:-}
dir=${2:-bpftool-build}

die() { echo "build-bpftool.sh: $*" >&2; exit 1; }

case $method in
upstream)
	command -v git >/dev/null || die "git not found"
	if [ ! -d "$dir/.git" ]; then
		git clone --recurse-submodules https://github.com/libbpf/bpftool.git "$dir"
	fi
	make -C "$dir/src" -j"$(nproc)"
	bin="$dir/src/bpftool"
	;;
ubuntu-kernel)
	command -v apt-get >/dev/null || die "apt-get not found (Debian/Ubuntu only)"
	command -v dpkg-source >/dev/null || die "dpkg-source not found (install dpkg-dev)"
	# Source package of the running kernel, e.g. linux-oem-6.14 or linux-hwe-6.8
	img=$(dpkg -S "/boot/vmlinuz-$(uname -r)" 2>/dev/null | cut -d: -f1) ||
		die "no package owns /boot/vmlinuz-$(uname -r)"
	src=$(dpkg-query -W -f='${source:Package}' "$img")
	ver=$(dpkg-query -W -f='${source:Version}' "$img")
	echo "kernel image $img -> source package $src $ver"
	mkdir -p "$dir"
	(cd "$dir" && apt-get source "$src=$ver") ||
		die "apt-get source failed: enable deb-src entries (Ubuntu: 'Source code' in Software & Updates)"
	tree=$(find "$dir" -mindepth 1 -maxdepth 1 -type d -name 'linux*' | head -n1)
	[ -n "$tree" ] || die "kernel source tree not found in $dir"
	make -C "$tree/tools/bpf/bpftool" -j"$(nproc)"
	bin="$tree/tools/bpf/bpftool/bpftool"
	;;
*)
	sed -n '2,25p' "$0"; exit 2
	;;
esac

file "$bin"
"$bin" version
echo "built: $bin"
