// loader_libbpf.c
// Compile: gcc -o loader_libbpf loader_libbpf.c -lbpf -lelf -lz

#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <errno.h>
#include <string.h>
#include <net/if.h>
#include <unistd.h>

#include <bpf/libbpf.h>
#include <bpf/bpf.h>

static void err_exit(const char *msg) {
    perror(msg);
    exit(EXIT_FAILURE);
}

int main(int argc, char **argv) {
    struct bpf_object *obj = NULL;
    struct bpf_program *prog;
    struct bpf_link *link_xdp = NULL, *link_tp = NULL;
    int ifindex;
    int prog_fd;
    const char *ifname;

    if (argc != 2) {
        fprintf(stderr, "Usage: sudo %s <ifname>\n", argv[0]);
        return 1;
    }
    ifname = argv[1];

    ifindex = if_nametoindex(ifname);
    if (ifindex == 0)
        err_exit("if_nametoindex");

    /* Load BPF object file containing both programs (we will open each .o separately) */
    /* 1) Load XDP program object (hello.bpf.o) */
    if (bpf_prog_load("hello.bpf.o", BPF_PROG_TYPE_XDP, &obj, &prog_fd) == 0) {
        printf("Loaded hello.bpf.o\n");
        /* attach XDP using helper bpf_set_link_xdp_fd */
        if (bpf_set_link_xdp_fd(ifindex, prog_fd, 0) < 0) {
            fprintf(stderr, "Failed to attach XDP: %s\n", strerror(errno));
            // continue to cleanup
        } else {
            printf("Attached XDP program to %s (ifindex=%d)\n", ifname, ifindex);
            /* We won't have a bpf_link* here (bpf_prog_load used), but the program is attached */
        }
        /* close prog fd (attach keeps a ref) */
        close(prog_fd);
    } else {
        fprintf(stderr, "Failed to load hello.bpf.o\n");
    }

    /* 2) Load raw tracepoint program (hello-func.bpf.o) using libbpf object APIs */
    struct bpf_object *obj_tp = NULL;
    int err;

    obj_tp = bpf_object__open_file("hello-func.bpf.o", NULL);
    if (!obj_tp) {
        fprintf(stderr, "bpf_object__open_file failed for hello-func.bpf.o\n");
        goto done;
    }
    err = bpf_object__load(obj_tp);
    if (err) {
        fprintf(stderr, "bpf_object__load failed: %d\n", err);
        goto done;
    }

    /* find program by section name (section declared as "raw_tp/" in your source - adjust if needed) */
    bpf_object__for_each_program(prog, obj_tp) {
        const char *sec = bpf_program__section_name(prog);
        if (!sec) continue;
        printf("Found prog section: %s\n", sec);
        /* section in your file is SEC("raw_tp/") so sec might start with "raw_tp/" or "raw_tp/hello" */
        if (strstr(sec, "raw_tp") != NULL || bpf_program__type(prog) == BPF_PROG_TYPE_RAW_TRACEPOINT) {
            struct bpf_link *link = bpf_program__attach(prog);
            if (!link) {
                fprintf(stderr, "bpf_program__attach failed for section %s\n", sec);
            } else {
                printf("Attached raw tracepoint program (section %s)\n", sec);
                link_tp = link; // keep link to detach later
                break;
            }
        }
    }

    printf("Program(s) loaded. Tail /sys/kernel/debug/tracing/trace_pipe to see bpf_printk messages.\n");
    printf("Press Enter to detach and exit...\n");
    getchar();

done:
    if (link_tp)
        bpf_link__destroy(link_tp);
    if (obj_tp)
        bpf_object__close(obj_tp);

    /* detach XDP */
    if (bpf_set_link_xdp_fd(ifindex, -1, 0) < 0) {
        if (errno != EINVAL && errno != ENOENT)
            fprintf(stderr, "bpf_set_link_xdp_fd detach failed: %s\n", strerror(errno));
    } else {
        printf("Detached XDP from %s\n", ifname);
    }

    return 0;
}
