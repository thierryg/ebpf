# Learning eBPF ch.7 — Program and attachment types

A `hello` program attached through different tracing attachment types (fentry and kprobe at `do_execve`). Note: on ARM, fentry needs kernel 6.0.

**Toolchain:** libbpf + clang/LLVM

**Build / run:**

```sh
make
```

_Source: lizrice/learning-ebpf — companion code for the book *Learning eBPF* (Liz Rice, O'Reilly, 2023). License: Apache-2.0._

---

## Upstream README (chapter 7)

# Chapter 7 - eBPF Program and Attachment Types

Chapter 7 examples not currently running on ARM processor

* fentry at do_execve() (fentry requires kernel version 6.0 on ARM)
* kprobe at do_execve() - libbpf: prog 'kprobe_do_execve': failed to create kprobe 'do_execve+0x0' perf event: No such file or directory