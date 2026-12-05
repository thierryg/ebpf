# XDP dropworld

A minimal XDP program that drops packets — the "hello world" of XDP packet dropping.

**Toolchain:** clang/LLVM + llc (older emit-llvm/llc BPF build)

**Build / run:**

```sh
make                 # builds all *.c in the dir to BPF objects
# load with iproute2 (ip/tc) or bpftool; see upstream README
```

_Source: ebpf-tutorial (ACM CSUR "Fast Packet Processing with eBPF and XDP") — examples/dropworld.c. License: see upstream (Makefile: GPL-2.0 OR BSD-2-Clause)._

---

