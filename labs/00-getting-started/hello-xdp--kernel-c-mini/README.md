# Minimal XDP hello (plain clang)

a bare XDP program (bpf_printk + XDP_PASS) built directly with clang and loaded with `ip link`.

**Toolchain:** clang (`-target bpf`) + iproute2 + bpftool. No libbpf loader.

```sh
clang -O2 -target bpf -c hello_bpf.c -o hello_bpf.o -I /usr/include/x86_64-linux-gnu/
sudo ip link set dev <iface> xdp obj hello_bpf.o sec xdp
```

_
