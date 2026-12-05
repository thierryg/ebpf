# EECS6891 — Hello world

A tracepoint program that prints the PID of each program context; the course's first libbpf C example.

**Toolchain:** libbpf + clang/LLVM (plain C course example)

**Build / run:**

```sh
make
sudo ./hello_world.out   # see the example's readme
```

_Source: EECS6891-eBPF-Tutorial (Columbia University eBPF seminar) — 1_hello_world. License: see upstream (no license file)._

---

## Upstream readme


But : analyse chaque contexte de programme via un tracepoint de façon à a afficher leur pid

$ make

$ sudo ./hello_world.out

A ouvrir dans un autre terminal :

$ sudo cat /sys/kernel/debug/tracing/trace_pipe
