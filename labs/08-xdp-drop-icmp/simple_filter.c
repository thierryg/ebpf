// SPDX-License-Identifier: GPL-3.0-only
/*
 * Derived from the "simple filter" example of the talk "Modify your kernel at
 * runtime with eBPF!" (Capitole du Libre 2024), GPL v3 (see LICENSE).
 * Changes: interface argument, generic XDP mode, error handling, SIGTERM.
 *
 * simple_filter.c -- load simple_filter.bpf.o through its skeleton, attach it
 * to an interface with XDP, print the number of dropped packets every 2 s,
 * detach on Ctrl-C.
 *
 *   sudo ./simple_filter [IFACE]      (default: lo)
 */
#include <errno.h>
#include <net/if.h>
#include <signal.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <linux/if_link.h>
#include <bpf/libbpf.h>
#include "simple_filter.skel.h"

static volatile sig_atomic_t quit;

static void on_sigint(int sig)
{
	(void)sig;
	quit = 1;
}

int main(int argc, char **argv)
{
	const char *iface = argc > 1 ? argv[1] : "lo";
	/* generic (SKB) mode works with every driver, including lo */
	__u32 flags = XDP_FLAGS_SKB_MODE;
	struct simple_filter_bpf *skel;
	int ifindex, prog_fd, key = 0, ret;
	__u64 count = 0;

	ifindex = if_nametoindex(iface);
	if (!ifindex) {
		fprintf(stderr, "unknown interface %s\n", iface);
		return 1;
	}

	signal(SIGINT, on_sigint);
	signal(SIGTERM, on_sigint);

	skel = simple_filter_bpf__open_and_load();
	if (!skel) {
		fprintf(stderr, "failed to open/load the BPF object\n");
		return 1;
	}

	prog_fd = bpf_program__fd(skel->progs.drop_icmp);
	ret = bpf_xdp_attach(ifindex, prog_fd, flags, NULL);
	if (ret) {
		fprintf(stderr, "bpf_xdp_attach(%s): %s\n", iface, strerror(-ret));
		simple_filter_bpf__destroy(skel);
		return 1;
	}
	printf("Dropping ICMP on %s; try: ping -c3 127.0.0.1 (Ctrl-C to stop)\n", iface);

	while (!quit) {
		ret = bpf_map__lookup_elem(skel->maps.drop_count, &key, sizeof(key),
					   &count, sizeof(count), 0);
		if (!ret)
			printf("%llu packets dropped\n", (unsigned long long)count);
		sleep(2);
	}

	bpf_xdp_detach(ifindex, flags, NULL);
	simple_filter_bpf__destroy(skel);
	return 0;
}
