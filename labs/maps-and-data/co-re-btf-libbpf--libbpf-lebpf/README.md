# Learning eBPF ch.5 — CO-RE, BTF and libbpf

libbpf CO-RE examples: `hello-buffer-config` (BPF + user-space C + header), a `find-map.c` helper and an `xdp.bpf.c`. Used in the book to explore the BTF data and compare the libbpf approach to the earlier BCC examples.

**Toolchain:** libbpf + clang/LLVM (CO-RE)

**Build / run:**

```sh
make
```

_Source: lizrice/learning-ebpf — companion code for the book *Learning eBPF* (Liz Rice, O'Reilly, 2023). License: Apache-2.0._

---

## Upstream README (chapter 5)

# Chapter 5 - CO-RE, BTF and libbpf

Run `make` to build the examples in this file. In the book you'll explore the
BTF data associated with the example code, as well as comparing the libbpf
approach to earlier BCC examples.


Problems with the `make`? Make sure you have followed the instructions to [build and install libbpf](https://github.com/lizrice/learning-ebpf/tree/main?tab=readme-ov-file#building-libbpf-and-installing-header-files). 
