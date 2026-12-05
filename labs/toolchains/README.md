# Toolchains

The examples in this SDK are built with several eBPF front ends. Each example's
README names the one it needs.

| Toolchain | Install | Notes |
|---|---|---|
| **libbpf + CO-RE (C)** | `clang llvm libbpf-dev libelf-dev zlib1g-dev pkg-config` + `bpftool` | The reference path; curated (★) examples build with the shared `common.mk`. `bpftool` generates `vmlinux.h` and the skeletons. |
| **eunomia-bpf** | prebuilt `ecc` and `ecli` in `eunomia/bin/` | Compile a `.bpf.c` with `ecc`, run the resulting `package.json` with `ecli`. See `eunomia/README.md`. |
| **BCC** | `bpfcc-tools python3-bpfcc` (Debian/Ubuntu) | Python front end; compiles the embedded C at run time with LLVM. |
| **bpftrace** | `bpftrace` | High-level tracing language; run `.bt` scripts directly. |
| **Go (cilium/ebpf)** | Go ≥ 1.21, `go install github.com/cilium/ebpf/cmd/bpf2go@latest`, clang | `go generate` compiles the BPF C and generates Go bindings. |
| **Rust (Aya / libbpf-rs)** | Rust nightly, `bpf-linker` (Aya) or `libbpf-cargo` | `cargo build`; Aya is pure Rust, libbpf-rs wraps libbpf. |

## eunomia/bin

`ecc` and `ecli` are **prebuilt x86-64 Linux binaries** from
[eunomia-bpf](https://github.com/eunomia-bpf/eunomia-bpf) (MIT). They are kept
here so the eunomia examples run without a separate install. On another
architecture, or to get the latest version, download them from the eunomia-bpf
releases instead:

```sh
wget https://github.com/eunomia-bpf/eunomia-bpf/releases/latest/download/ecli
wget https://github.com/eunomia-bpf/eunomia-bpf/releases/latest/download/ecc
chmod +x ecc ecli
```
