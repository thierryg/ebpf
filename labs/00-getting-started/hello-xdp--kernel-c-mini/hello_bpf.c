#include <linux/bpf.h>
#include <bpf/bpf_helpers.h>

SEC("xdp")
int hello_xdp(struct xdp_md *ctx) {
    bpf_printk("Hello eBPF LinuxMaine!\n");
    return XDP_PASS;
}

char _license[] SEC("license") = "GPL";
