# 06 — BCC (Python front end)

BCC embeds the eBPF C code in a Python script, compiles it at run time with
LLVM, loads it and attaches it. Install on Debian/Ubuntu:
`sudo apt install bpfcc-tools python3-bpfcc linux-headers-$(uname -r)`.

| Script | Program type | What it shows |
|---|---|---|
| `hello.py` | kprobe on `clone()` | `bpf_trace_printk` + `trace_print()` |
| `udp_port_count.py` | XDP (generic mode) | `BPF_HASH` map shared with Python, read every 2 s |

```sh
sudo python3 hello.py
sudo python3 udp_port_count.py lo
echo hi | nc -u -w1 127.0.0.1 5353          # in another terminal
```

Ready-made BCC tools (Debian/Ubuntu add the `-bpfcc` suffix):
`execsnoop-bpfcc`, `opensnoop-bpfcc`, `tcpconnect-bpfcc`, `biolatency-bpfcc`,
`profile-bpfcc`, `trace-bpfcc`.

BCC is convenient for prototyping, but needs LLVM and kernel headers on every
target machine and compiles at each start: for deployable tools, prefer
libbpf + CO-RE (labs 07 and 08).
