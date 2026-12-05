# 08 — XDP filter: drop ICMP, count drops (libbpf skeleton)

The example used in the slides ("Writing eBPF programs: a simple example"
and "Writing our user-space program"), completed so that it builds and runs.

Derived from the "simple filter" example that accompanies the talk
"Modify your kernel at runtime with eBPF!" (Capitole du Libre 2024,
Toulouse). Licensed under the **GPL v3** like the original: see `LICENSE`.

```sh
make build
sudo ./simple_filter lo            # attaches in XDP generic mode
ping -c3 127.0.0.1                 # in another terminal: no replies (also ping -6 ::1)
# Ctrl-C in the first terminal detaches the program; ping works again
```

Expected output:

```text
Dropping ICMP on lo; try: ping -c3 127.0.0.1 (Ctrl-C to stop)
0 packets dropped
3 packets dropped
```

Every dropped echo request is counted: `ping` sends one per second.

Same program without the C loader:

```sh
make load IFACE=lo          # ip link set dev lo xdpgeneric obj simple_filter.bpf.o sec xdp
make count                  # bpftool map dump name drop_count
make unload IFACE=lo
```

Key points: bounds checks against `data_end` before every packet access
(the verifier enforces them), `bpf_htons()` for network byte order, an
atomic increment because XDP runs in parallel on several CPUs, and
`bpf_xdp_attach()` / `bpf_xdp_detach()` (libbpf ≥ 0.8) to manage the hook.
