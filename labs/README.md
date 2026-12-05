# eBPF labs

Clean, self-contained examples that go with the slides. Each lab has its own
README, Makefile or script, and expected output.

| Lab | Topic | Hook / tool | Build |
|---|---|---|---|
| [`01-hello-xdp`](01-hello-xdp/) | Minimal XDP program, iproute2 + bpftool workflow | XDP | clang |
| [`02-execve-tracer`](02-execve-tracer/) | Trace `execve()`, `vmlinux.h`, `bpftool prog load ... autoattach` | tracepoint | clang |
| [`03-kprobe-tracefs`](03-kprobe-tracefs/) | kprobe on `do_sys_openat2` without eBPF code | tracefs `kprobe_events` | — (shell) |
| [`04-uprobe-tracefs`](04-uprobe-tracefs/) | uretprobe on bash `readline()`, symbol → file offset | tracefs `uprobe_events` | — (shell) |
| [`05-bpftrace`](05-bpftrace/) | opensnoop, bytes read, latency histograms, block I/O latency, profiling | bpftrace | — |
| [`06-bcc`](06-bcc/) | Hello world on `clone()`, UDP packets per port | BCC (Python) | — |
| [`07-libbpf-ringbuf`](07-libbpf-ringbuf/) | execsnoop: skeleton, CO-RE, ring buffer, `.rodata` configuration | tracepoint + libbpf | clang + cc |
| [`08-xdp-drop-icmp`](08-xdp-drop-icmp/) | Drop ICMP/ICMPv6, counter map, skeleton loader | XDP + libbpf | clang + cc |
| [`09-tc-ingress`](09-tc-ingress/) | tc classifier on the ingress hook | tc / clsact | clang |
| [`10-kyanos`](10-kyanos/) | Build the Kyanos network analyzer | third-party tool | go |
| [`tools/`](tools/) | `check-env.sh` (kernel options, BTF, tools), `build-bpftool.sh` | — | — |

## Requirements

Debian/Ubuntu:

```sh
sudo apt install clang llvm make gcc pkg-config libbpf-dev libelf-dev zlib1g-dev \
     linux-tools-common linux-tools-$(uname -r) iproute2 \
     bpftrace bpfcc-tools python3-bpfcc linux-headers-$(uname -r)
tools/check-env.sh          # or: make check-env
```

The kernel needs `CONFIG_BPF_SYSCALL`, `CONFIG_DEBUG_INFO_BTF` (for
`vmlinux.h` and CO-RE) and the options listed by `check-env.sh`; recent
distribution kernels have them (e.g. Ubuntu ≥ 20.10, Debian ≥ 11, Fedora ≥ 31,
RHEL ≥ 8.2). If the packaged `bpftool` is missing or
too old, build one with `tools/build-bpftool.sh upstream`.

## Building

```sh
make                 # vmlinux.h + every compiled lab, as an unprivileged user
make -C 07-libbpf-ringbuf
make clean
```

- `include/vmlinux.h` is generated from the running kernel
  (`bpftool btf dump file /sys/kernel/btf/vmlinux format c`) and is not
  versioned.
- Overridable variables (see `common.mk`): `CLANG`, `BPFTOOL`, `LIBBPF_CFLAGS`,
  `LIBBPF_LDLIBS`, `SUDO`, `TRACEFS`, and per lab `IFACE`, `XDP_MODE`.
- Loading and attaching programs needs **root** (or `CAP_BPF` plus
  `CAP_PERFMON`/`CAP_NET_ADMIN`): each lab's `load`/`run` target uses `sudo`.

## Safety

- Network labs default to the **loopback** interface (`IFACE=lo`) in XDP
  generic mode: they cannot cut a remote session.
- Lab 08 **drops ICMP** while it runs; Ctrl-C detaches it. If a loader is
  killed, detach by hand: `sudo ip link set dev lo xdpgeneric off`.
- Always run the `unload`/`stop` target; check what is left with
  `sudo bpftool prog show`, `sudo bpftool net show`, `ls /sys/fs/bpf`.

## Licenses

The labs are written for this training and licensed under the GPL v2
(SPDX headers), except `08-xdp-drop-icmp`, derived from a GPL v3 example (see
its `LICENSE`). eBPF programs declare `SEC("license") = "GPL"` because
GPL-only helpers such as `bpf_trace_printk()` require it.
