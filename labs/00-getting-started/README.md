# Getting started

12 example(s). ★ marks curated, build-tested examples written for this repository (they build with `make` and the shared `common.mk`); the others are organized upstream examples kept with their original build files — see each example's README and LICENSE.

| Example | Toolchain | License | Source | What it shows |
|---|---|---|---|---|
| [`bcc-basics--bcc-lebpf`](bcc-basics--bcc-lebpf/) | BCC (Python) | Apache-2.0 | lizrice/learning-ebpf | BCC Python intro: kprobe, tracepoint, maps, ring buffer, tail calls (book ch.2) |
| [`further-reading--docs`](further-reading--docs/) | docs | MIT | eunomia-bpf/bpf-developer-tutorial | Curated reference list of eBPF papers, projects, and a security reading note (docs only). |
| [`getting-started--go-guide`](getting-started--go-guide/) | Go (cilium/ebpf) | see upstream | eBPF-Guide | standalone Go snippet showing a basic cilium/ebpf flow |
| [`hello--kernel-c-eecs`](hello--kernel-c-eecs/) | plain libbpf C | see-upstream | EECS6891-eBPF-Tutorial | Tracepoint hello world printing PIDs (Columbia EECS6891, ex.1) |
| [`hello-clone-counter--bcc-beginners`](hello-clone-counter--bcc-beginners/) | BCC (Python) | Apache-2.0 | ebpf-beginners | a first BCC Python program printing from eBPF |
| [`hello-world--go`](hello-world--go/) | Go (cilium/ebpf) | see upstream | intro-ebpf-with-go | a minimal eBPF program loaded from Go with bpf2go, writing to the trace pipe |
| [`hello-xdp--kernel-c-mini`](hello-xdp--kernel-c-mini/) | plain libbpf C | unstated | hello | bare XDP program built with clang and loaded via ip link |
| ★ [`hello-xdp--libbpf`](hello-xdp--libbpf/) | libbpf + CO-RE (C) | GPL-2.0 | this repo (curated) | Smallest XDP program: logs each packet to the trace buffer and returns XDP_PASS |
| [`helloworld--eunomia`](helloworld--eunomia/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf/bpf-developer-tutorial | A minimal handle_tp program printing from a tracepoint, built and run with the eunomia ecc/ecli framework. |
| [`intro-concepts-and-tools--docs`](intro-concepts-and-tools--docs/) | docs | MIT | eunomia-bpf/bpf-developer-tutorial | Overview of eBPF concepts, the kernel architecture, and the toolchain used throughout the tutorial (docs only). |
| [`minimal--eunomia-core`](minimal--eunomia-core/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf | the smallest eunomia program: a single bpf_printk |
| [`program-anatomy--libbpf-lebpf`](program-anatomy--libbpf-lebpf/) | libbpf + CO-RE (C) | Apache-2.0 | lizrice/learning-ebpf | Anatomy of a program: libbpf object, C loader and BCC loader side by side (book ch.3) |
