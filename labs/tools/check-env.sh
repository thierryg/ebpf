#!/bin/sh
# check-env.sh -- check that this machine can build and run the eBPF labs.
#
# Runs without root. Reports: kernel version, BPF-related kernel options,
# BTF availability, memlock limit, unprivileged BPF setting, and the tools
# used by the labs. Exit status: 0 if nothing essential is missing.

set -u

missing=0
ok()   { printf '  [ ok ] %s\n' "$*"; }
warn() { printf '  [warn] %s\n' "$*"; }
bad()  { printf '  [FAIL] %s\n' "$*"; missing=1; }

echo "Kernel: $(uname -r) ($(uname -m))"

# Kernel configuration: /proc/config.gz (CONFIG_IKCONFIG_PROC) or /boot/config-*
cfg=""
if [ -r /proc/config.gz ]; then
	cfg=$(zcat /proc/config.gz)
elif [ -r "/boot/config-$(uname -r)" ]; then
	cfg=$(cat "/boot/config-$(uname -r)")
fi

echo "Kernel options:"
if [ -z "$cfg" ]; then
	warn "kernel configuration not found (/proc/config.gz or /boot/config-$(uname -r))"
else
	for opt in CONFIG_BPF CONFIG_BPF_SYSCALL CONFIG_BPF_JIT CONFIG_BPF_EVENTS \
	           CONFIG_DEBUG_INFO_BTF CONFIG_KPROBE_EVENTS CONFIG_UPROBE_EVENTS \
	           CONFIG_NET_CLS_BPF CONFIG_NET_SCH_INGRESS CONFIG_XDP_SOCKETS CONFIG_BPF_LSM; do
		val=$(printf '%s\n' "$cfg" | sed -n "s/^$opt=//p")
		case $val in
		y|m) ok "$opt=$val" ;;
		*)   case $opt in
		     CONFIG_BPF|CONFIG_BPF_SYSCALL|CONFIG_BPF_EVENTS|CONFIG_DEBUG_INFO_BTF) bad "$opt is not set" ;;
		     *) warn "$opt is not set (some labs or tools will not work)" ;;
		     esac ;;
		esac
	done
fi

echo "Runtime:"
if [ -r /sys/kernel/btf/vmlinux ]; then ok "BTF: /sys/kernel/btf/vmlinux"; else bad "no /sys/kernel/btf/vmlinux (needed for vmlinux.h and CO-RE)"; fi
if [ -d /sys/fs/bpf ]; then ok "bpffs directory /sys/fs/bpf"; else warn "/sys/fs/bpf missing: mount -t bpf bpf /sys/fs/bpf"; fi
unpriv=$(cat /proc/sys/kernel/unprivileged_bpf_disabled 2>/dev/null || echo "?")
ok "kernel.unprivileged_bpf_disabled=$unpriv (1 or 2: loading programs needs root/CAP_BPF)"
# shellcheck disable=SC3045 # ulimit -l: supported by dash, bash, busybox
ok "memlock limit: $(ulimit -l) KiB (kernels >= 5.11 account BPF memory with cgroups instead)"

echo "Tools:"
for t in clang llc bpftool ip tc make cc pkg-config; do
	if command -v "$t" >/dev/null 2>&1; then ok "$t: $(command -v "$t")"; else bad "$t not found"; fi
done
for t in bpftrace python3; do
	if command -v "$t" >/dev/null 2>&1; then ok "$t: $(command -v "$t")"; else warn "$t not found (lab 05/06)"; fi
done
if pkg-config --exists libbpf 2>/dev/null; then
	ok "libbpf $(pkg-config --modversion libbpf)"
else
	bad "libbpf development files not found (Debian/Ubuntu: libbpf-dev)"
fi
if python3 -c 'import bcc' 2>/dev/null; then ok "python3 bcc module"; else warn "python3 bcc module not found (lab 06: python3-bpfcc)"; fi

echo
if [ "$missing" -eq 0 ]; then echo "Environment OK."; else echo "Some requirements are missing (see FAIL lines)."; fi
exit "$missing"
