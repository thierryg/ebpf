#!/bin/sh
# uprobe-bash-readline.sh -- log every command line typed in bash, with a
# uretprobe on readline() defined through tracefs (no eBPF code needed).
#
# Usage (root):
#   ./uprobe-bash-readline.sh start [BINARY]   arm the probe (default /bin/bash)
#   ./uprobe-bash-readline.sh watch            follow the events; Ctrl-C to stop
#   ./uprobe-bash-readline.sh stop             disable and remove the probe
#
# uprobe_events needs a FILE OFFSET, not a virtual address: the script reads
# the symbol's address with readelf and converts it with the program headers.

set -eu

TRACEFS=${TRACEFS:-/sys/kernel/tracing}
[ -d "$TRACEFS/events" ] || TRACEFS=/sys/kernel/debug/tracing
EVENT=lm_readline
BIN=$(readlink -f "${2:-/bin/bash}")

die() { echo "uprobe-bash-readline.sh: $*" >&2; exit 1; }

# Print the file offset of symbol $2 in ELF file $1 (POSIX sh + any awk).
sym_offset() {
	vaddr=$(readelf -W --dyn-syms --syms "$1" 2>/dev/null |
		awk -v s="$2" '$8 == s && $4 == "FUNC" && $2 !~ /^0+$/ { print $2; exit }')
	[ -n "$vaddr" ] || return 1
	v=$((0x$vaddr))
	# Find the PT_LOAD segment that contains vaddr: offset = vaddr - p_vaddr + p_offset
	readelf -W -l "$1" | awk '$1 == "LOAD" { print $2, $3, $6 }' |
	while read -r off va sz; do
		if [ "$v" -ge "$((va))" ] && [ "$v" -lt "$((va + sz))" ]; then
			printf '0x%x\n' "$((v - va + off))"
			return 0
		fi
	done
}

[ "$(id -u)" -eq 0 ] || die "must be run as root"
[ -w "$TRACEFS/uprobe_events" ] || die "no uprobe_events in $TRACEFS (CONFIG_UPROBE_EVENTS?)"

case ${1:-} in
start)
	off=$(sym_offset "$BIN" readline) || die "readline not found in $BIN (stripped binary?)"
	# r: return probe; $retval is readline()'s return value, a char * in user memory
	echo "r:$EVENT $BIN:$off cmd=+0(\$retval):ustring" >> "$TRACEFS/uprobe_events"
	echo 1 > "$TRACEFS/events/uprobes/$EVENT/enable"
	echo "probe $EVENT armed on $BIN:$off (readline); type commands in a new bash, then run '$0 watch'"
	;;
watch)
	cat "$TRACEFS/trace_pipe"
	;;
stop)
	if [ -d "$TRACEFS/events/uprobes/$EVENT" ]; then
		echo 0 > "$TRACEFS/events/uprobes/$EVENT/enable"
		echo "-:$EVENT" >> "$TRACEFS/uprobe_events"
	fi
	echo "probe $EVENT removed"
	;;
*)
	sed -n '2,12p' "$0"; exit 2
	;;
esac
