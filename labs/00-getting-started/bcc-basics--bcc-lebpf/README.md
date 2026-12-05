# Learning eBPF ch.2 — BCC basics

The first programs from *Learning eBPF*: a kprobe `hello.py`, a syscall-entry tracepoint `hello-file`, a BPF map (`hello-map.py`), perf/ring buffers (`hello-buffer.py`, `hello-file-ring-buffer.py`) and a tail-call demo (`hello-tail.py`). A gentle, Python-based introduction to eBPF.

**Toolchain:** BCC (Python)

**Build / run:**

```sh
sudo python3 hello.py        # and the other hello-*.py scripts
```

_Source: lizrice/learning-ebpf — companion code for the book *Learning eBPF* (Liz Rice, O'Reilly, 2023). License: Apache-2.0._

---

## Upstream README (chapter 2)

# Chapter 2

You'll need [BCC](https://github.com/iovisor/bcc) installed for the examples in this directory.

* `hello.py` - simple example that emits trace messages triggered by a kprobe
* `hello-file` - similar simple example, attached to a syscall entry tracepoint
* `hello-map.py` - introduce the concept of a BPF map
* `hello-buffer.py` - use a ring buffer to convey information to user space
* `hello-file-ring-buffer.py` - like hello-file but passing information using a ring buffer
* `hello-tail.py` - simple demo of eBPF tail calls

