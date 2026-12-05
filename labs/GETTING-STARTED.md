# Getting started

A suggested path through the catalog, from first program to specialized topics.
Full index: [`README.md`](README.md). Each example's README names the toolchain
it needs; set it up from [`toolchains/README.md`](toolchains/README.md).

Build-tested examples are marked ★ — start with those.

## 0. Check your machine

```sh
tools/check-env.sh          # kernel config, BTF, tools, libbpf, bcc
```

## 1. First programs

- ★ [`00-getting-started/hello-xdp--libbpf`](00-getting-started/hello-xdp--libbpf/) — the smallest XDP program (libbpf + CO-RE)
- [`00-getting-started/helloworld--eunomia`](00-getting-started/helloworld--eunomia/) — the same idea with the eunomia toolchain (no build step)
- [`00-getting-started/hello-world--go`](00-getting-started/hello-world--go/) — with Go and cilium/ebpf
- [`00-getting-started/minimal--eunomia-core`](00-getting-started/minimal--eunomia-core/) — the minimal eunomia package

## 2. Tracing the kernel and user space

- ★ [`tracing/kprobe-openat--tracefs`](tracing/kprobe-openat--tracefs/) and ★ [`tracing/uretprobe-bash-readline--tracefs`](tracing/uretprobe-bash-readline--tracefs/) — the raw tracefs mechanism, no eBPF code
- ★ [`tracing/execve-tracer--libbpf`](tracing/execve-tracer--libbpf/) — a tracepoint tracer in C
- ★ [`tracing/syscall-count--bcc`](tracing/syscall-count--bcc/) — the same, with BCC/Python
- [`tracing/opensnoop--eunomia`](tracing/opensnoop--eunomia/), [`tracing/execsnoop--eunomia`](tracing/execsnoop--eunomia/) — classic snoop tools
- Browse the rest of [`tracing/`](tracing/): fentry, uprobes, syscall tracing

## 3. Maps and getting data to user space

- ★ [`maps-and-data/execsnoop-ringbuf--libbpf`](maps-and-data/execsnoop-ringbuf--libbpf/) — a production-shaped tool with a ring buffer
- [`maps-and-data/bootstrap--libbpf`](maps-and-data/bootstrap--libbpf/) — the libbpf-bootstrap reference layout
- [`maps-and-data/`](maps-and-data/) also covers the user ring buffer and BTF-enabled uprobes

## 4. High-level tracing with bpftrace

- ★ [`bpftrace/bpftrace-starter--bpftrace`](bpftrace/bpftrace-starter--bpftrace/) — opensnoop, latency and profiling one-liners and scripts
- [`bpftrace/`](bpftrace/) for more

## 5. Networking

- ★ [`networking/xdp-drop-icmp--libbpf`](networking/xdp-drop-icmp--libbpf/) — XDP packet filtering with a counter map
- ★ [`networking/tc-ingress--libbpf`](networking/tc-ingress--libbpf/) — a tc/clsact classifier
- [`networking/`](networking/) — XDP processing, tc, sockops, load balancing, packet capture

## 6. Profiling and performance

- [`profiling/`](profiling/) — runqlat, profile, memleak, biopattern, funclatency, …

## 7. Security

- [`security/`](security/) — BPF LSM, access control, TLS inspection, process-hiding **detection**

## 8. Going further

- [`scheduling/`](scheduling/) — custom CPU schedulers with sched_ext (scx)
- [`advanced/`](advanced/) — kfuncs, HID-BPF, CUDA/GPU, energy, Go/Rust/userspace runtimes, tools

The slide deck (`../slides/ebpf-linux-slides.pdf`) is the companion reference:
sections IX–XVI walk through several of these examples, and sections XVII–XXII
describe the whole tool ecosystem.
