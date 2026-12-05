/* SPDX-License-Identifier: GPL-2.0 */
/* execsnoop.h -- event layout shared by the eBPF program and the loader. */
#ifndef EXECSNOOP_H
#define EXECSNOOP_H

#define TASK_COMM_LEN 16
#define MAX_FILENAME_LEN 128

struct event {
	__u32 pid;
	__u32 ppid;
	__u32 uid;
	char comm[TASK_COMM_LEN];
	char filename[MAX_FILENAME_LEN];
};

#endif /* EXECSNOOP_H */
