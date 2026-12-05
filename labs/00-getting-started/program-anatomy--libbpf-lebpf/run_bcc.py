#!/usr/bin/env python3
"""
run_bcc.py
Charge hello.bpf.c en XDP sur une interface et hello-func.bpf.c sur raw tracepoint (sys_enter)
Affiche les messages bpf_printk (trace_pipe) et nettoie proprement.
Usage: sudo ./run_bcc.py <ifname>
"""

import sys
import os
import signal
import subprocess
from bcc import BPF

if len(sys.argv) != 2:
    print("Usage: sudo {} <ifname>".format(sys.argv[0]))
    sys.exit(1)

IFACE = sys.argv[1]

# vérifier qu'on est root
if os.geteuid() != 0:
    print("Ce script doit être lancé en root (sudo).")
    sys.exit(1)

b_xdp = None
b_tp = None
trace_proc = None

def cleanup(signum=None, frame=None):
    global b_xdp, b_tp, trace_proc
    print("\nCleanup...")
    try:
        if b_xdp:
            print("Detaching XDP from", IFACE)
            b_xdp.remove_xdp(IFACE, 0)
    except Exception as e:
        print("Warning detach XDP:", e)
    try:
        if b_tp:
            # BCC détache automatiquement à la destruction de l'objet BPF,
            # mais on supprime la référence pour forcer le GC.
            b_tp = None
    except Exception as e:
        print("Warning detach tracepoint:", e)
    try:
        if trace_proc:
            trace_proc.terminate()
    except Exception:
        pass
    sys.exit(0)

signal.signal(signal.SIGINT, cleanup)
signal.signal(signal.SIGTERM, cleanup)

print("Loading XDP program from hello.bpf.c ...")
# compile & load the XDP C file (bcc will compile it)
b_xdp = BPF(src_file="hello.bpf.c", cflags=["-O2"])
fn_xdp = b_xdp.load_func("hello", BPF.XDP)
print("Attaching XDP program to", IFACE)
b_xdp.attach_xdp(IFACE, fn_xdp, 0)

print("Loading raw tracepoint program from hello-func.bpf.c ...")
b_tp = BPF(src_file="hello-func.bpf.c", cflags=["-O2"])
fn_tp = b_tp.load_func("hello", BPF.RAW_TRACEPOINT)
print("Attaching raw tracepoint to sys_enter")
b_tp.attach_raw_tracepoint("sys_enter", fn_tp)

print("Tailing trace_pipe (CTRL+C pour quitter)...\n")
trace_proc = subprocess.Popen(["/bin/cat", "/sys/kernel/debug/tracing/trace_pipe"], stdout=sys.stdout)

# attend indéfiniment jusqu'à Ctrl+C
signal.pause()
