# Learning eBPF ch.6 — The eBPF verifier

`hello-verifier.bpf.c` (+ user-space C and header) is meant to be edited as the book suggests to trigger a variety of verifier rejections, so you can read and understand verifier logs.

**Toolchain:** libbpf + clang/LLVM

**Build / run:**

```sh
make        # then edit the program to provoke verifier errors
```

_Source: lizrice/learning-ebpf — companion code for the book *Learning eBPF* (Liz Rice, O'Reilly, 2023). License: Apache-2.0._

---

## Upstream README (chapter 6)

# Chapter 6 - The eBPF Verifier

Use `make` to build the example code. Make edits as suggested in the book to
cause a variety of verification errors when you attempt to load the program into
the kernel.

Problems with the `make`? Make sure you have followed the instructions to [build and install libbpf](https://github.com/lizrice/learning-ebpf/tree/main?tab=readme-ov-file#building-libbpf-and-installing-header-files). 
