// SPDX-License-Identifier: GPL-2.0
/*
 * execsnoop.c -- user side: load the eBPF program through its skeleton,
 * attach it, and print the events read from the ring buffer.
 *
 *   sudo ./execsnoop            every user
 *   sudo ./execsnoop -u 1000    only processes of UID 1000
 */
#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <bpf/libbpf.h>
#include "execsnoop.h"
#include "execsnoop.skel.h"

static volatile sig_atomic_t exiting;

static void on_signal(int sig)
{
	(void)sig;
	exiting = 1;
}

/* libbpf messages (verifier log, errors); debug messages hidden */
static int libbpf_print(enum libbpf_print_level level, const char *fmt, va_list args)
{
	if (level == LIBBPF_DEBUG)
		return 0;
	return vfprintf(stderr, fmt, args);
}

/* Called by ring_buffer__poll() for every event */
static int handle_event(void *ctx, void *data, size_t size)
{
	const struct event *e = data;
	char ts[16];
	time_t now = time(NULL);

	(void)ctx;
	if (size < sizeof(*e))
		return 0;
	strftime(ts, sizeof(ts), "%H:%M:%S", localtime(&now));
	printf("%-8s %-7u %-7u %-6u %-16s %s\n", ts, e->pid, e->ppid, e->uid, e->comm, e->filename);
	return 0;
}

int main(int argc, char **argv)
{
	struct execsnoop_bpf *skel;
	struct ring_buffer *rb = NULL;
	int opt, err;
	long uid = -1;

	while ((opt = getopt(argc, argv, "u:h")) != -1) {
		switch (opt) {
		case 'u':
			uid = strtol(optarg, NULL, 10);
			break;
		default:
			fprintf(stderr, "usage: %s [-u UID]\n", argv[0]);
			return opt == 'h' ? 0 : 1;
		}
	}

	libbpf_set_print(libbpf_print);
	signal(SIGINT, on_signal);
	signal(SIGTERM, on_signal);

	/* 1. open: parse the embedded object, create the skeleton */
	skel = execsnoop_bpf__open();
	if (!skel) {
		fprintf(stderr, "failed to open the BPF skeleton\n");
		return 1;
	}

	/* 2. configure before load: .rodata becomes read-only (and constant for the verifier) */
	skel->rodata->target_uid = (__u32)uid;

	/* 3. load: create the maps, apply CO-RE relocations, run the verifier */
	err = execsnoop_bpf__load(skel);
	if (err) {
		fprintf(stderr, "failed to load the BPF program: %s\n", strerror(-err));
		goto cleanup;
	}

	/* 4. attach: SEC("tracepoint/...") tells libbpf where */
	err = execsnoop_bpf__attach(skel);
	if (err) {
		fprintf(stderr, "failed to attach: %s\n", strerror(-err));
		goto cleanup;
	}

	rb = ring_buffer__new(bpf_map__fd(skel->maps.events), handle_event, NULL, NULL);
	if (!rb) {
		err = -errno;
		fprintf(stderr, "failed to create the ring buffer: %s\n", strerror(errno));
		goto cleanup;
	}

	printf("%-8s %-7s %-7s %-6s %-16s %s\n", "TIME", "PID", "PPID", "UID", "COMM", "FILENAME");
	while (!exiting) {
		err = ring_buffer__poll(rb, 100 /* ms */);
		if (err == -EINTR) {
			err = 0;
			break;
		}
		if (err < 0) {
			fprintf(stderr, "ring_buffer__poll: %s\n", strerror(-err));
			break;
		}
	}

cleanup:
	ring_buffer__free(rb);
	execsnoop_bpf__destroy(skel);	/* detach, unload, free */
	return err < 0 ? 1 : 0;
}
