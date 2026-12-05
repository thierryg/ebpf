// SPDX-License-Identifier: GPL-3.0-only
/*
 * simple_filter.bpf.c -- XDP program that drops ICMP and ICMPv6 packets and
 * counts them in an array map read by user space.
 *
 * Derived from the "simple filter" example of the talk "Modify your kernel at
 * runtime with eBPF!" (Capitole du Libre 2024), licensed under the GPL v3
 * (see LICENSE). Changes: 64-bit atomic counter, comments.
 */
#include <linux/bpf.h>
#include <linux/if_ether.h>
#include <linux/ip.h>
#include <linux/ipv6.h>
#include <linux/in6.h>
#include <linux/in.h>
#include <bpf/bpf_endian.h>
#include <bpf/bpf_helpers.h>

struct {
	__uint(type, BPF_MAP_TYPE_ARRAY);
	__type(key, int);
	__type(value, __u64);
	__uint(max_entries, 1);
} drop_count SEC(".maps");

SEC("xdp")
int drop_icmp(struct xdp_md *ctx)
{
	void *data_end = (void *)(long)ctx->data_end;
	void *data = (void *)(long)ctx->data;
	struct ethhdr *eth = data;
	struct ipv6hdr *ip6;
	struct iphdr *ip;
	__u64 *count;
	int key = 0;

	/* Bounds checks: mandatory, the verifier rejects any unchecked access */
	if ((void *)(eth + 1) > data_end)
		return XDP_DROP;		/* truncated frame */

	switch (eth->h_proto) {
	case bpf_htons(ETH_P_IP):
		ip = (void *)(eth + 1);
		if ((void *)(ip + 1) > data_end)
			return XDP_DROP;
		if (ip->protocol != IPPROTO_ICMP)
			return XDP_PASS;
		break;
	case bpf_htons(ETH_P_IPV6):
		ip6 = (void *)(eth + 1);
		if ((void *)(ip6 + 1) > data_end)
			return XDP_DROP;
		if (ip6->nexthdr != IPPROTO_ICMPV6)	/* extension headers not followed */
			return XDP_PASS;
		break;
	default:
		return XDP_PASS;			/* neither IPv4 nor IPv6 */
	}

	bpf_printk("Dropping ICMP packet!");

	count = bpf_map_lookup_elem(&drop_count, &key);
	if (count)
		__sync_fetch_and_add(count, 1);	/* atomic: XDP runs on several CPUs */

	return XDP_DROP;
}

char LICENSE[] SEC("license") = "GPL";
