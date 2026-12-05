# eBPF examples SDK

A catalog of **104 eBPF examples**, organized by theme, covering every toolchain of the ecosystem: libbpf + CO-RE (C), eunomia-bpf, BCC, bpftrace, Go (cilium/ebpf) and Rust (Aya / libbpf-rs).

Examples marked **★** are curated and build-tested for this repository (they compile with `make` using the shared `common.mk`, no root needed to build). All other examples are collected from upstream projects, cleaned (binaries, vendored libraries and generated headers removed) and kept with their **original build files, README and LICENSE** — build them with the toolchain named in each example's README.

## Layout

```
labs/
  common.mk            shared build rules (libbpf CO-RE C examples)
  include/             vmlinux.h is generated here (not versioned)
  tools/               check-env.sh, build-bpftool.sh
  toolchains/          prebuilt eunomia-bpf ecc/ecli and toolchain notes

  00-getting-started/  Getting started
  tracing/             Tracing (kprobes, uprobes, tracepoints, fentry)
  networking/          Networking (XDP, tc, sockets)
  security/            Security (LSM, access control, enforcement)
  profiling/           Profiling and performance
  scheduling/          Scheduling (sched_ext)
  maps-and-data/       Maps and data transfer
  advanced/            Advanced and specialized
  bpftrace/            bpftrace scripts
```

## Themes

| Theme | Examples | |
|---|--:|---|
| [`00-getting-started/`](00-getting-started/) | 12 | Getting started |
| [`tracing/`](tracing/) | 23 | Tracing (kprobes, uprobes, tracepoints, fentry) |
| [`networking/`](networking/) | 23 | Networking (XDP, tc, sockets) |
| [`security/`](security/) | 9 | Security (LSM, access control, enforcement) |
| [`profiling/`](profiling/) | 10 | Profiling and performance |
| [`scheduling/`](scheduling/) | 2 | Scheduling (sched_ext) |
| [`maps-and-data/`](maps-and-data/) | 8 | Maps and data transfer |
| [`advanced/`](advanced/) | 14 | Advanced and specialized |
| [`bpftrace/`](bpftrace/) | 3 | bpftrace scripts |

## By toolchain

| Toolchain | Examples |
|---|--:|
| libbpf + CO-RE (C) | 39 |
| eunomia-bpf (ecc/ecli) | 29 |
| plain libbpf C | 10 |
| BCC (Python) | 7 |
| docs | 5 |
| bpftrace | 5 |
| Go (cilium/ebpf) | 4 |
| tracefs (no eBPF code) | 2 |
| Rust (Aya / libbpf-rs) | 2 |
| external tool build | 1 |

## By source

Every example keeps its upstream license. See each example's `LICENSE`.

| Upstream source | Examples | License |
|---|--:|---|
| eunomia-bpf/bpf-developer-tutorial | 51 | MIT |
| eunomia-bpf | 14 | MIT |
| this repo (curated) | 10 | GPL-2.0 (GPL-3.0 for the ICMP filter) |
| lizrice/learning-ebpf | 8 | Apache-2.0 |
| ebpf-tutorial | 5 | GPL-2.0 OR BSD-2-Clause |
| EECS6891-eBPF-Tutorial | 4 | see upstream |
| ebpf-beginners | 3 | Apache-2.0 |
| intro-ebpf-with-go | 3 | see upstream |
| eBPF-Guide | 2 | see upstream |
| linuxmaine-22112025 | 2 | CC BY-SA 3.0 |
| hello | 1 | see upstream |
| ebpf_simple_filter | 1 | GPL-3.0 |

## Building

The ★ curated examples build with the shared rules:

```sh
sudo apt install clang llvm libbpf-dev libelf-dev zlib1g-dev \
                 pkg-config linux-tools-$(uname -r)   # Debian/Ubuntu
make            # builds the curated, build-tested examples
tools/check-env.sh
```

Each toolchain needs its own tools; see [`toolchains/README.md`](toolchains/README.md):

- **libbpf C**: clang ≥ 12, libbpf, bpftool (generates `vmlinux.h` and skeletons)
- **eunomia-bpf**: `ecc` and `ecli` (prebuilt in `toolchains/eunomia/bin/`, x86-64)
- **BCC**: `bpfcc-tools`, `python3-bpfcc`
- **bpftrace**: `bpftrace`
- **Go**: Go ≥ 1.21 and `bpf2go` (cilium/ebpf)
- **Rust**: a nightly toolchain, `bpf-linker` and the Aya crates

Loading eBPF programs needs root (or `CAP_BPF` + `CAP_NET_ADMIN`/`CAP_PERFMON`); run the examples in a VM or a test machine. See [`GETTING-STARTED.md`](GETTING-STARTED.md) for a suggested path through the catalog.
