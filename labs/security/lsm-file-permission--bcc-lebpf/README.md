# Learning eBPF ch.9 — LSM security example

`hello-lsm.py` attaches to the `security_file_permission()` LSM hook, a minimal example of using eBPF for security enforcement via the BPF LSM API.

**Toolchain:** BCC (Python); BPF LSM (kernel 5.7+, lsm=bpf)

**Build / run:**

```sh
sudo python3 hello-lsm.py
```

_Source: lizrice/learning-ebpf — companion code for the book *Learning eBPF* (Liz Rice, O'Reilly, 2023). License: Apache-2.0._

---

## Upstream README (chapter 9)

# Chapter 9 - Security example

You'll need [BCC](https://github.com/iovisor/bcc) installed for the examples in this directory.

- `hello-lsm.py` - simple example attaching to security_file_permission(), part of the LSM API

Note that you need some knowledge of the kernel's `struct file` to use the parameters passed to this API function. 