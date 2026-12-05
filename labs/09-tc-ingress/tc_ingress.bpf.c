// SPDX-License-Identifier: GPL-2.0
/*
 * tc_ingress.bpf.c -- traffic control (tc) classifier attached to the ingress
 * hook of an interface: logs IPv4 packets and lets everything through.
 *
 * Unlike XDP, a tc program sees a struct __sk_buff (the socket buffer
 * already allocated by the stack) and can also be attached on EGRESS.
 */
#include "vmlinux.h"
#include <bpf/bpf_endian.h>
#include <bpf/bpf_helpers.h>

#define TC_ACT_OK	0	/* from <linux/pkt_cls.h>: continue processing */
#define ETH_P_IP	0x0800	/* from <linux/if_ether.h> */

SEC("tc")
int tc_ingress(struct __sk_buff *ctx)
{
	void *data_end = (void *)(__u64)ctx->data_end;
	void *data = (void *)(__u64)ctx->data;
	struct ethhdr *l2;
	struct iphdr *l3;

	if (ctx->protocol != bpf_htons(ETH_P_IP))
		return TC_ACT_OK;

	l2 = data;
	if ((void *)(l2 + 1) > data_end)
		return TC_ACT_OK;

	l3 = (struct iphdr *)(l2 + 1);
	if ((void *)(l3 + 1) > data_end)
		return TC_ACT_OK;

	bpf_printk("tc ingress: len=%u ttl=%u proto=%u", ctx->len, l3->ttl, l3->protocol);
	return TC_ACT_OK;
}

char LICENSE[] SEC("license") = "GPL";
