# Advanced and specialized

14 example(s). ★ marks curated, build-tested examples written for this repository (they build with `make` and the shared `common.mk`); the others are organized upstream examples kept with their original build files — see each example's README and LICENSE.

| Example | Toolchain | License | Source | What it shows |
|---|---|---|---|---|
| [`chacha8-crypto--kernel-c-tut`](chacha8-crypto--kernel-c-tut/) | plain libbpf C | GPL-2.0/BSD-2-Clause | ebpf-tutorial | ChaCha8 cipher implemented in eBPF (ACM CSUR tutorial) |
| [`cuda-events--libbpf`](cuda-events--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Traces CUDA GPU operations by uprobing the CUDA runtime, with bpftrace variants |
| [`ebpf-guide-notes--docs`](ebpf-guide-notes--docs/) | docs | see upstream | eBPF-Guide | curated resource list and security glossary (reference docs) |
| [`ebpf-on-android--docs`](ebpf-on-android--docs/) | docs | MIT | eunomia-bpf/bpf-developer-tutorial | Guide to building and running eBPF programs on Android (docs only). |
| [`energy-monitor--libbpf`](energy-monitor--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Per-process power/energy estimation from scheduler and RAPL data via eBPF |
| [`goroutine-state--eunomia`](goroutine-state--eunomia/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf/bpf-developer-tutorial | Traces Go goroutine state transitions via uprobes on the Go runtime |
| [`hid-input-modifier--libbpf`](hid-input-modifier--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Fixes/alters a broken HID input device at runtime with HID-BPF, no kernel patch |
| [`kfuncs-kernel-module--libbpf`](kfuncs-kernel-module--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Defines custom kfuncs in a kernel module and calls them from an eBPF program |
| ★ [`kyanos--tool`](kyanos--tool/) | external tool build | GPL-2.0 | this repo (curated) | Builds the Kyanos eBPF network analyzer and shows its watch/stat commands |
| [`mysql-query-trace--bpftrace`](mysql-query-trace--bpftrace/) | bpftrace | MIT | eunomia-bpf/bpf-developer-tutorial | Traces MySQL query dispatch (dispatch_command) with a bpftrace USDT/uprobe script |
| [`nginx-trace--bpftrace`](nginx-trace--bpftrace/) | bpftrace | MIT | eunomia-bpf/bpf-developer-tutorial | Traces Nginx request handling with a bpftrace script |
| [`uprobe-rust-target--rust`](uprobe-rust-target--rust/) | Rust (Aya / libbpf-rs) | MIT | eunomia-bpf/bpf-developer-tutorial | Rust target applications (helloworld, args) to be traced with uprobes; shows Rust symbol handling |
| [`userspace-ebpf-overview--doc`](userspace-ebpf-overview--doc/) | docs | MIT | eunomia-bpf/bpf-developer-tutorial | Overview article comparing user-space eBPF runtimes (uBPF, rbpf, bpftime) and Wasm |
| [`verifier--libbpf-lebpf`](verifier--libbpf-lebpf/) | libbpf + CO-RE (C) | Apache-2.0 | lizrice/learning-ebpf | Provoking and reading eBPF verifier errors (book ch.6) |
