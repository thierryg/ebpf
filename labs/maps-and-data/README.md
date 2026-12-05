# Maps and data transfer

8 example(s). ★ marks curated, build-tested examples written for this repository (they build with `make` and the shared `common.mk`); the others are organized upstream examples kept with their original build files — see each example's README and LICENSE.

| Example | Toolchain | License | Source | What it shows |
|---|---|---|---|---|
| [`bootstrap--eunomia-core`](bootstrap--eunomia-core/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf | the libbpf "bootstrap" pattern: ring buffer events + .rodata config |
| [`bootstrap--libbpf`](bootstrap--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Full libbpf CO-RE example with a user-space loader, ring buffer, and a skeleton; traces process exec and exit. |
| [`bpf-syscall-config--bcc-lebpf`](bpf-syscall-config--bcc-lebpf/) | BCC (Python) | Apache-2.0 | lizrice/learning-ebpf | The bpf() syscall and config maps, observed from BCC (book ch.4) |
| [`btf-uprobe-core--libbpf`](btf-uprobe-core--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Extends CO-RE to user space by merging BTF so one uprobe program runs across binary versions |
| [`co-re-btf-libbpf--libbpf-lebpf`](co-re-btf-libbpf--libbpf-lebpf/) | libbpf + CO-RE (C) | Apache-2.0 | lizrice/learning-ebpf | CO-RE, BTF and libbpf; compares with BCC (book ch.5) |
| [`detach-textreplace--libbpf`](detach-textreplace--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Shows the eBPF program lifecycle: load, pin and keep a program running after the loader exits |
| ★ [`execsnoop-ringbuf--libbpf`](execsnoop-ringbuf--libbpf/) | libbpf + CO-RE (C) | GPL-2.0 | this repo (curated) | Production-shaped CO-RE tool: ring buffer, .rodata config, skeleton |
| [`user-ringbuf--libbpf`](user-ringbuf--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Sends data from user space to the kernel asynchronously with the BPF user ring buffer |
