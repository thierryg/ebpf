#!/bin/bash
set -e

IFACE="$1"

if [ -z "$IFACE" ]; then
    echo "Usage: sudo $0 <interface>"
    echo "Example: sudo $0 eth0"
    exit 1
fi

echo "[1/7] Compilation des programmes BPF..."

clang -target bpf -I/usr/include/x86_64-linux-gnu -g -O2 -c hello.bpf.c -o hello.bpf.o
clang -target bpf -I/usr/include/x86_64-linux-gnu -g -O2 -c hello-func.bpf.c -o hello-func.bpf.o

echo "[2/7] Chargement XDP sur interface $IFACE..."

# détacher XDP si déjà présent
ip link set dev "$IFACE" xdp off 2>/dev/null || true

# attacher le programme XDP
ip link set dev "$IFACE" xdp obj hello.bpf.o sec xdp

echo "[3/7] Chargement raw tracepoint..."

# monter bpffs si pas déjà monté
mount | grep /sys/fs/bpf >/dev/null || mount -t bpf none /sys/fs/bpf

bpftool prog load hello-func.bpf.o /sys/fs/bpf/hello-func

echo "[4/7] Attacher raw tracepoint (sys_enter)..."
bpftool prog attach pinned /sys/fs/bpf/hello-func raw_tracepoint sys_enter

echo "[5/7] Lancement du trace_pipe..."
echo "--------------------------------------------"
echo "Les messages bpf_printk vont s’afficher ici :"
echo "  - Hello World <n>   (XDP)"
echo "  - Syscall: <id>     (tracepoint)"
echo "Appuyez sur CTRL+C pour quitter."
echo "--------------------------------------------"

# afficher les logs en continu
sudo cat /sys/kernel/debug/tracing/trace_pipe &
TRACE_PID=$!

# trap Ctrl+C pour cleanup
cleanup() {
    echo "[6/7] Nettoyage... "
    kill $TRACE_PID 2>/dev/null || true

    echo "Détach XDP..."
    ip link set dev "$IFACE" xdp off || true

    echo "Détach raw tracepoint..."
    bpftool prog detach pinned /sys/fs/bpf/hello-func raw_tracepoint sys_enter 2>/dev/null || true

    echo "Supprime fichier bpffs..."
    rm -f /sys/fs/bpf/hello-func 2>/dev/null || true

    echo "[7/7] Fini."
}
trap cleanup EXIT

# attendre indéfiniment
wait
