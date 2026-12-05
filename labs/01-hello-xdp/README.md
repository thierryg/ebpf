# 01 — Hello XDP

The smallest useful XDP program: for every packet received on an interface,
it writes a line to the kernel trace buffer and returns `XDP_PASS`.

```sh
make build                    # clang -target bpf -> hello_xdp.bpf.o
make load                     # attach to lo (XDP generic mode)
ping -c3 127.0.0.1            # in another terminal: generate traffic
make trace                    # bpf_printk output, Ctrl-C to stop
make status                   # ip link / bpftool net / bpftool prog
make unload                   # detach
```

Expected trace lines:

```text
ping-12345 [003] ..s21 1234.567890: bpf_trace_printk: Hello eBPF LinuX Maine! ifindex=1
```

Notes:

- `ip link set dev lo xdpgeneric obj hello_xdp.bpf.o sec xdp` loads the
  object, runs the verifier, and attaches the program from section `xdp`.
- On a real NIC, use `IFACE=eth0 XDP_MODE=xdpdrv` if the driver supports
  native XDP; `xdpgeneric` works with any driver but is slower.
- This program includes `<linux/bpf.h>` instead of `vmlinux.h`. On
  Debian/Ubuntu that header needs `<asm/types.h>` from
  `/usr/include/<multiarch>/`: `common.mk` adds it to the include path.
