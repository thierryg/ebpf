# Security (LSM, access control, enforcement)

9 example(s). ★ marks curated, build-tested examples written for this repository (they build with `make` and the shared `common.mk`); the others are organized upstream examples kept with their original build files — see each example's README and LICENSE.

| Example | Toolchain | License | Source | What it shows |
|---|---|---|---|---|
| [`access-control--kernel-c-eecs`](access-control--kernel-c-eecs/) | plain libbpf C | see-upstream | EECS6891-eBPF-Tutorial | eBPF access control / policy enforcement (Columbia EECS6891, ex.4) |
| [`lsm-connect--eunomia`](lsm-connect--eunomia/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf/bpf-developer-tutorial | Uses a BPF LSM hook on socket connect to detect and block connections to a target address. |
| [`lsm-connect--eunomia-core`](lsm-connect--eunomia-core/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf | block outbound connections to a target IP with a BPF LSM program |
| [`lsm-file-permission--bcc-lebpf`](lsm-file-permission--bcc-lebpf/) | BCC (Python) | Apache-2.0 | lizrice/learning-ebpf | BPF LSM on security_file_permission() (book ch.9) |
| [`pidhide--libbpf`](pidhide--libbpf/) | libbpf + CO-RE (C) | BSD-3-Clause | eunomia-bpf/bpf-developer-tutorial | Shows how eBPF can hide a PID from /proc by filtering getdents64 (defensive/detection study). |
| [`send-signal--eunomia`](send-signal--eunomia/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf/bpf-developer-tutorial | Kills a process from kernel space with bpf_send_signal when it triggers a chosen syscall/event |
| [`sslsniff--libbpf`](sslsniff--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Captures SSL/TLS plaintext by uprobing OpenSSL read/write before encryption |
| [`sudo-add--libbpf`](sudo-add--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Demonstrates privilege escalation by rewriting /etc/sudoers content on the fly as a process reads it |
| [`text-replace--libbpf`](text-replace--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Transparently replaces text in file reads from kernel space (uprobe/tracepoint on read) |
