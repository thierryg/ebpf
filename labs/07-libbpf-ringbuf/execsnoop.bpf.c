// SPDX-License-Identifier: GPL-2.0
/*
 * execsnoop.bpf.c -- kernel side: send one event per execve() to user space
 * through a ring buffer.
 *
 * CO-RE (Compile Once, Run Everywhere): BPF_CORE_READ() records field offsets
 * as relocations that libbpf adjusts to the running kernel at load time.
 */
#include "vmlinux.h"
#include <bpf/bpf_helpers.h>
#include <bpf/bpf_core_read.h>
#include "execsnoop.h"

/* Ring buffer shared with user space (size: power of 2, multiple of the page size) */
struct {
	__uint(type, BPF_MAP_TYPE_RINGBUF);
	__uint(max_entries, 256 * 1024);
} events SEC(".maps");

/* Set by user space before loading (read-only data, .rodata section) */
const volatile __u32 target_uid = (__u32)-1;	/* -1: every user */

SEC("tracepoint/syscalls/sys_enter_execve")
int handle_execve(struct trace_event_raw_sys_enter *ctx)
{
	struct task_struct *task;
	struct event *e;
	__u32 uid = (__u32)bpf_get_current_uid_gid();

	if (target_uid != (__u32)-1 && uid != target_uid)
		return 0;

	/* Reserve space in the ring buffer; NULL if it is full (event dropped) */
	e = bpf_ringbuf_reserve(&events, sizeof(*e), 0);
	if (!e)
		return 0;

	task = (struct task_struct *)bpf_get_current_task();
	e->pid = bpf_get_current_pid_tgid() >> 32;
	e->ppid = BPF_CORE_READ(task, real_parent, tgid);
	e->uid = uid;
	bpf_get_current_comm(e->comm, sizeof(e->comm));
	bpf_probe_read_user_str(e->filename, sizeof(e->filename), (const void *)ctx->args[0]);

	bpf_ringbuf_submit(e, 0);
	return 0;
}

char LICENSE[] SEC("license") = "GPL";
