# Tracing (kprobes, uprobes, tracepoints, fentry)

23 example(s). ★ marks curated, build-tested examples written for this repository (they build with `make` and the shared `common.mk`); the others are organized upstream examples kept with their original build files — see each example's README and LICENSE.

| Example | Toolchain | License | Source | What it shows |
|---|---|---|---|---|
| [`bashreadline--eunomia-core`](bashreadline--eunomia-core/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf | capture interactive bash commands via a uprobe on readline |
| [`clone-count-by-uid--bcc-beginners`](clone-count-by-uid--bcc-beginners/) | BCC (Python) | Apache-2.0 | ebpf-beginners | counts clone() calls per UID in a BPF hash |
| [`execsnoop--eunomia`](execsnoop--eunomia/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf/bpf-developer-tutorial | Hooks the execve tracepoint and streams events to user space through a perf event array. |
| ★ [`execve-tracer--libbpf`](execve-tracer--libbpf/) | libbpf + CO-RE (C) | GPL-2.0 | this repo (curated) | Tracepoint on sys_enter_execve: logs PID, comm and program path |
| [`execve-tracer--libbpf-linuxmaine`](execve-tracer--libbpf-linuxmaine/) | libbpf + CO-RE (C) | CC BY-SA 3.0 | linuxmaine-22112025 | author minimal tracepoint tracer of execve() with bpftool |
| [`exitsnoop--eunomia`](exitsnoop--eunomia/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf/bpf-developer-tutorial | Hooks the process-exit tracepoint and streams events through a BPF ring buffer. |
| [`fentry-link--eunomia-core`](fentry-link--eunomia-core/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf | attach to a function with fentry/fexit trampolines |
| [`fentry-unlink--eunomia`](fentry-unlink--eunomia/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf/bpf-developer-tutorial | Uses fentry/fexit (BTF trampolines) on do_unlinkat, the lower-overhead alternative to kprobes. |
| [`kprobe-link--eunomia-core`](kprobe-link--eunomia-core/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf | attach to a kprobe using the link-based API |
| ★ [`kprobe-openat--tracefs`](kprobe-openat--tracefs/) | tracefs (no eBPF code) | GPL-2.0 | this repo (curated) | Dynamic kprobe event on do_sys_openat2 without writing eBPF code |
| [`kprobe-unlink--eunomia`](kprobe-unlink--eunomia/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf/bpf-developer-tutorial | Attaches a kprobe/kretprobe to do_unlinkat to trace file unlink attempts. |
| [`mdflush--eunomia-core`](mdflush--eunomia-core/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf | trace md (software RAID) flush events |
| [`opensnoop--eunomia`](opensnoop--eunomia/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf/bpf-developer-tutorial | Hooks the openat tracepoint and filters by PID/UID using read-only global variables. |
| [`opensnoop--eunomia-core`](opensnoop--eunomia-core/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf | trace open()/openat() syscalls system-wide |
| [`program-attachment-types--libbpf-lebpf`](program-attachment-types--libbpf-lebpf/) | libbpf + CO-RE (C) | Apache-2.0 | lizrice/learning-ebpf | fentry vs kprobe attachment at do_execve (book ch.7) |
| [`sigsnoop--eunomia`](sigsnoop--eunomia/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf/bpf-developer-tutorial | Tracks signal-generation syscalls and stores per-PID state in a BPF hash map. |
| [`sigsnoop--eunomia-core`](sigsnoop--eunomia-core/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf | trace signals delivered between processes (with a WASM userspace variant) |
| ★ [`syscall-count--bcc`](syscall-count--bcc/) | BCC (Python) | GPL-2.0 | this repo (curated) | BCC/Python kprobe that counts system calls per process |
| [`syscall-hijack--libbpf`](syscall-hijack--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Modifies system call arguments/behavior from eBPF (exec hijack and open redirect demos) |
| [`syscount--kernel-c-eecs`](syscount--kernel-c-eecs/) | plain libbpf C | see-upstream | EECS6891-eBPF-Tutorial | Per-syscall counter with a BPF map (Columbia EECS6891, ex.2) |
| [`trace-readline--go`](trace-readline--go/) | Go (cilium/ebpf) | see upstream | intro-ebpf-with-go | a uprobe on bash readline, read from a Go userspace program |
| [`uprobe-bashreadline--eunomia`](uprobe-bashreadline--eunomia/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf/bpf-developer-tutorial | Attaches a uretprobe to readline in /bin/bash to capture interactive commands. |
| ★ [`uretprobe-bash-readline--tracefs`](uretprobe-bash-readline--tracefs/) | tracefs (no eBPF code) | GPL-2.0 | this repo (curated) | Logs every command typed in bash by probing readline() return |
