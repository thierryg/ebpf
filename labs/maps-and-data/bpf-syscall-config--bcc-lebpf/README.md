# Learning eBPF ch.4 — The bpf() system call

`hello-buffer-config.py` and `hello-ring-buffer-config.py` illustrate the `bpf()` system calls behind map creation and lookup, and show updating a `config` map at run time with bpftool.

**Toolchain:** BCC (Python)

**Build / run:**

```sh
sudo python3 hello-buffer-config.py
bpftool map update name config key 0x2 0 0 0 value hex 48 65 6c 6c 6f 20 32 0 0 0 0 0
```

_Source: lizrice/learning-ebpf — companion code for the book *Learning eBPF* (Liz Rice, O'Reilly, 2023). License: Apache-2.0._

---

## Upstream README (chapter 4)

# Chapter 4 - The bpf() System Call

In this chapter I'll walk you through the system calls invoked by these example
programs `hello-buffer-config.py` and `hello-ring-buffer-config.py`.

## Exercises

Example solution to using `bpftool` to update the `config` map:

```
bpftool map update name config key 0x2 0 0 0 value hex 48 65 6c 6c 6f 20 32 0 0 0 0 0
```