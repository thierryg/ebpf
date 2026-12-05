#!/bin/sh
# kprobe-open.sh -- trace file opens with a kprobe defined through tracefs.
#
# No eBPF and no compiler involved: the kernel's dynamic event interface
# (kprobe_events) arms a probe on an internal kernel function and writes its
# arguments to the trace buffer. It is the mechanism eBPF kprobes build on.
#
# Usage (root):
#   ./kprobe-open.sh start [FUNC]   arm and enable the probe (default FUNC: do_sys_openat2)
#   ./kprobe-open.sh watch          follow the events; Ctrl-C to stop
#   ./kprobe-open.sh stop           disable and remove the probe
#
# $argN fetch arguments (kernel >= 4.20 on x86_64/arm64) are portable across
# architectures, unlike register names (%di, %si...). ":ustring" (kernel >= 5.5)
# reads a string from user memory.

set -eu

TRACEFS=${TRACEFS:-/sys/kernel/tracing}
[ -d "$TRACEFS/events" ] || TRACEFS=/sys/kernel/debug/tracing
EVENT=lm_open
FUNC=${2:-do_sys_openat2}

die() { echo "kprobe-open.sh: $*" >&2; exit 1; }
[ "$(id -u)" -eq 0 ] || die "must be run as root"
[ -w "$TRACEFS/kprobe_events" ] || die "no kprobe_events in $TRACEFS (CONFIG_KPROBE_EVENTS?)"

case ${1:-} in
start)
	grep -qw "$FUNC" /proc/kallsyms || die "kernel function '$FUNC' not found (try do_sys_open on older kernels)"
	# do_sys_openat2(int dfd, const char __user *filename, struct open_how *how)
	echo "p:$EVENT $FUNC dfd=\$arg1:s32 filename=+0(\$arg2):ustring" >> "$TRACEFS/kprobe_events"
	echo 1 > "$TRACEFS/events/kprobes/$EVENT/enable"
	echo "probe $EVENT armed on $FUNC; run '$0 watch'"
	;;
watch)
	cat "$TRACEFS/trace_pipe"
	;;
stop)
	if [ -d "$TRACEFS/events/kprobes/$EVENT" ]; then
		echo 0 > "$TRACEFS/events/kprobes/$EVENT/enable"
		echo "-:$EVENT" >> "$TRACEFS/kprobe_events"
	fi
	echo "probe $EVENT removed"
	;;
*)
	sed -n '2,15p' "$0"; exit 2
	;;
esac
