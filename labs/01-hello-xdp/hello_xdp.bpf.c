// SPDX-License-Identifier: GPL-2.0
/*
 * hello_xdp.bpf.c -- the smallest useful XDP program.
 *
 * Attached to a network interface, it runs for every received packet,
 * writes a line to the kernel trace buffer and lets the packet through.
 *
 * Read the output with:  sudo cat /sys/kernel/tracing/trace_pipe
 */
#include <linux/bpf.h>
#include <bpf/bpf_helpers.h>

SEC("xdp")
int hello_xdp(struct xdp_md *ctx)
{
	bpf_printk("Hello eBPF LinuX Maine! ifindex=%u", ctx->ingress_ifindex);
	return XDP_PASS;	/* hand the packet to the normal network stack */
}

/* A GPL-compatible license is required to call GPL-only helpers
 * such as bpf_trace_printk() (used by bpf_printk). */
char LICENSE[] SEC("license") = "GPL";
