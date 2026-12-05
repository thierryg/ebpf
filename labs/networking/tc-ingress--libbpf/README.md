# 09 — tc ingress classifier

An eBPF program attached to the **traffic control** ingress hook of an
interface: it logs every IPv4 packet (length, TTL, protocol) and returns
`TC_ACT_OK`.

```sh
make build
make load IFACE=lo
ping -c2 127.0.0.1           # in another terminal
make trace                   # Ctrl-C to stop
make unload IFACE=lo
```

Expected output:

```text
ping-7410 [000] b..1. 1500.123456: bpf_trace_printk: tc ingress: len=98 ttl=64 proto=1
```

XDP vs. tc:

| | XDP | tc (clsact) |
|---|---|---|
| Position | In the driver, before the socket buffer is allocated | In the stack, after `sk_buff` allocation |
| Direction | Ingress only | Ingress **and** egress |
| Context | `struct xdp_md` (raw frame) | `struct __sk_buff` (metadata: mark, priority, protocol…) |
| Typical use | DDoS mitigation, load balancing, very early drop | Policies, NAT, shaping, container networking |

Kernels ≥ 6.6 also offer **tcx**, a successor of the clsact attachment with
links (`bpftool net attach tcx_ingress ...`), used by Cilium.
