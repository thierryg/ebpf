#!/usr/bin/env python3
"""hello.py -- BCC "hello world": print a line on every clone() syscall.

BCC compiles the embedded C at run time (LLVM/clang), loads it, and attaches
it to the kprobe of the clone syscall.

    sudo python3 hello.py        (Ctrl-C to stop)
"""
from bcc import BPF

PROG = r"""
int hello(void *ctx)
{
    bpf_trace_printk("Hello, World!\n");
    return 0;
}
"""

b = BPF(text=PROG)
# get_syscall_fnname() returns the arch-specific symbol, e.g. __x64_sys_clone
b.attach_kprobe(event=b.get_syscall_fnname("clone"), fn_name="hello")
print("Tracing clone()... Ctrl-C to stop")
try:
    b.trace_print()
except KeyboardInterrupt:
    pass
