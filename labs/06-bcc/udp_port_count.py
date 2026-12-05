#!/usr/bin/env python3
"""udp_port_count.py -- count received UDP packets per destination port with
an XDP program, and print the counters every 2 seconds.

    sudo python3 udp_port_count.py [IFACE]     (default: lo; Ctrl-C to stop)

Generate traffic on lo, e.g.:  echo hi | nc -u -w1 127.0.0.1 5353
"""
import sys
import time

from bcc import BPF

PROG = r"""
#include <uapi/linux/bpf.h>
#include <linux/if_ether.h>
#include <linux/ip.h>
#include <linux/udp.h>
#include <linux/in.h>

BPF_HASH(port_count, u16, u64);

int count_udp(struct xdp_md *ctx)
{
    void *data = (void *)(long)ctx->data;
    void *data_end = (void *)(long)ctx->data_end;

    struct ethhdr *eth = data;
    if ((void *)(eth + 1) > data_end)
        return XDP_PASS;
    if (eth->h_proto != htons(ETH_P_IP))
        return XDP_PASS;

    struct iphdr *ip = (void *)(eth + 1);
    if ((void *)(ip + 1) > data_end || ip->protocol != IPPROTO_UDP)
        return XDP_PASS;

    /* honor the IP header length (options) */
    struct udphdr *udp = (void *)ip + ip->ihl * 4;
    if ((void *)(udp + 1) > data_end)
        return XDP_PASS;

    u16 dport = ntohs(udp->dest);
    port_count.increment(dport);
    return XDP_PASS;
}
"""

iface = sys.argv[1] if len(sys.argv) > 1 else "lo"
b = BPF(text=PROG)
fn = b.load_func("count_udp", BPF.XDP)
b.attach_xdp(iface, fn, BPF.XDP_FLAGS_SKB_MODE)  # generic mode: works on any interface
print(f"Counting UDP packets per destination port on {iface}... Ctrl-C to stop")
try:
    while True:
        time.sleep(2)
        for port, count in sorted(b["port_count"].items(), key=lambda kv: kv[0].value):
            print(f"  port {port.value:5d}: {count.value} packets")
        print("-" * 32)
except KeyboardInterrupt:
    pass
finally:
    b.remove_xdp(iface, BPF.XDP_FLAGS_SKB_MODE)
