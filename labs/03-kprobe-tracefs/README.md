# 03 — kprobe through tracefs

Trace every file open in the kernel **without writing any eBPF code**, using
the kernel's dynamic event interface. It is the mechanism that eBPF kprobe
programs build on.

```sh
sudo ./kprobe-open.sh start          # arm a kprobe on do_sys_openat2
sudo ./kprobe-open.sh watch          # Ctrl-C to stop
sudo ./kprobe-open.sh stop           # always clean up
```

Expected output:

```text
cat-5150 [002] ..... 812.345678: lm_open: (do_sys_openat2+0x0/0x110) dfd=-100 filename="/etc/hostname"
```

Under the hood (what the script writes):

```sh
echo 'p:lm_open do_sys_openat2 dfd=$arg1:s32 filename=+0($arg2):ustring' >> /sys/kernel/tracing/kprobe_events
echo 1 > /sys/kernel/tracing/events/kprobes/lm_open/enable
cat /sys/kernel/tracing/trace_pipe
echo 0 > /sys/kernel/tracing/events/kprobes/lm_open/enable
echo '-:lm_open' >> /sys/kernel/tracing/kprobe_events
```

- `p:` probe at function entry (`r:` for a return probe); `lm_open` is the
  event name; `$arg1`, `$arg2` are the function arguments.
- `do_sys_openat2()` is an **internal** kernel function: it can be renamed or
  inlined in another kernel version. Kprobes are powerful but not a stable
  ABI — prefer tracepoints when one exists (see lab 02).
- Older kernels: use `do_sys_open` and register names (`%di`, `%si` on
  x86_64) if `$argN` is not supported.
