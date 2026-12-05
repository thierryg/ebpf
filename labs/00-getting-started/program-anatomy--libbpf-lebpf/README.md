# Learning eBPF ch.3 — Anatomy of an eBPF program

The same "hello" program shown three ways: a libbpf C object (`hello.bpf.c`, `hello-func.bpf.c` + `Makefile`), a hand-written C loader (`loader_libbpf.c` + `Makefile-c-loader`), and a BCC runner (`run_bcc.py`). Use it to compare how an eBPF object is built, inspected and loaded.

**Toolchain:** libbpf + clang/LLVM (C); BCC for run_bcc.py

**Build / run:**

```sh
make                 # build the BPF object
./run-ebpf.sh        # load it with bpftool (see book ch.3)
```

_Source: lizrice/learning-ebpf — companion code for the book *Learning eBPF* (Liz Rice, O'Reilly, 2023). License: Apache-2.0._

---

## Upstream README (chapter 3)

# Chapter 3 - Anatomy of an eBPF Program

Make sure you have installed libbpf and its header files as described in the
main [README file](../README.md).

You should then be able to build the example code as an object file by running
`make` in this directory. See Chapter 3 of the book for instructions on what to
do with this object file.
