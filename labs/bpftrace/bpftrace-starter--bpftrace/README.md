# 05 — bpftrace scripts

High-level tracing scripts: bpftrace compiles them to eBPF, loads them and
prints the results. Install: `sudo apt install bpftrace`.

| Script | What it shows | Hook |
|---|---|---|
| `opensnoop.bt` | Files opened, per process | `tracepoint:syscalls:sys_enter_openat` |
| `read-bytes.bt` | Bytes read per process (on Ctrl-C) | `tracepoint:syscalls:sys_exit_read` |
| `syscall-latency.bt` | Latency histogram of `read()` | enter/exit tracepoints |
| `disklatency.bt` | Block I/O latency every 5 s | `tracepoint:block:block_rq_issue/complete` |
| `profile-kernel.bt` | Kernel stacks sampled at 99 Hz | `profile:hz:99` |

```sh
sudo bpftrace opensnoop.bt
sudo bpftrace -l 'tracepoint:syscalls:sys_enter_open*'      # list probes
sudo bpftrace -lv tracepoint:syscalls:sys_enter_openat      # show a probe's arguments
```

One-liners from the slides:

```sh
sudo bpftrace -e 'tracepoint:syscalls:sys_enter_execve { printf("%s -> %s\n", comm, str(args.filename)); }'
sudo bpftrace -e 'tracepoint:raw_syscalls:sys_enter { @[comm] = count(); }'
sudo bpftrace -e 'kprobe:do_nanosleep { printf("%s sleeps\n", comm); }'
sudo bpftrace -e 'uretprobe:/bin/bash:readline { printf("%s\n", str(retval)); }'
```

Syntax notes: bpftrace >= 0.21 accesses tracepoint arguments as
`args.field`; older releases (e.g. Ubuntu 22.04's 0.14) use `args->field`.
Maps (`@name`) are printed automatically when the script exits.
