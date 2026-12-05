# Networking (XDP, tc, sockets)

23 example(s). ★ marks curated, build-tested examples written for this repository (they build with `make` and the shared `common.mk`); the others are organized upstream examples kept with their original build files — see each example's README and LICENSE.

| Example | Toolchain | License | Source | What it shows |
|---|---|---|---|---|
| [`ip-proto-count--bcc-beginners`](ip-proto-count--bcc-beginners/) | BCC (Python) | Apache-2.0 | ebpf-beginners | counts received IP packets per L4 protocol |
| [`l7-http-tracing--libbpf`](l7-http-tracing--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Socket-filter + syscall tracepoints libbpf example reconstructing L7 (HTTP) traffic. |
| [`layer-coop--kernel-c-tut`](layer-coop--kernel-c-tut/) | plain libbpf C | GPL-2.0/BSD-2-Clause | ebpf-tutorial | Cross-layer cooperation example (ACM CSUR tutorial) |
| [`networking-examples--libbpf-lebpf`](networking-examples--libbpf-lebpf/) | libbpf + CO-RE (C) | Apache-2.0 | lizrice/learning-ebpf | XDP, socket filter, TC and tcpconnect networking demos (book ch.8) |
| [`packet-count--go`](packet-count--go/) | Go (cilium/ebpf) | see upstream | intro-ebpf-with-go | an XDP program counting packets, served as live metrics by a Go HTTP server |
| [`port-filter--kernel-c-tut`](port-filter--kernel-c-tut/) | plain libbpf C | GPL-2.0/BSD-2-Clause | ebpf-tutorial | XDP/eBPF port filter (ACM CSUR tutorial) |
| [`sockops-redirect--libbpf`](sockops-redirect--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Accelerates local socket-to-socket forwarding with sockops + sockmap redirect (Merbridge-style) |
| [`tc--eunomia-core`](tc--eunomia-core/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf | a tc (clsact) classifier on the ingress path |
| ★ [`tc-ingress--libbpf`](tc-ingress--libbpf/) | libbpf + CO-RE (C) | GPL-2.0 | this repo (curated) | clsact ingress BPF classifier logging IPv4 packets, returns TC_ACT_OK |
| [`tc-traffic-control--eunomia`](tc-traffic-control--eunomia/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf/bpf-developer-tutorial | A SCHED_CLS program attached on the tc ingress hook inspecting/annotating packets. |
| [`tcp-filter--kernel-c-tut`](tcp-filter--kernel-c-tut/) | plain libbpf C | GPL-2.0/BSD-2-Clause | ebpf-tutorial | XDP/eBPF TCP filter (ACM CSUR tutorial) |
| [`tcpconnlat--libbpf`](tcpconnlat--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | libbpf CO-RE tool measuring the latency of TCP connection establishment. |
| [`tcpstates--eunomia-core`](tcpstates--eunomia-core/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf | trace TCP state transitions per connection |
| [`tcpstates-tcprtt--libbpf`](tcpstates-tcprtt--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | libbpf tools recording TCP state transitions and smoothed round-trip time. |
| [`xdp--eunomia-core`](xdp--eunomia-core/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf | an XDP program that inspects incoming packets |
| [`xdp--kernel-c-eecs`](xdp--kernel-c-eecs/) | plain libbpf C | see-upstream | EECS6891-eBPF-Tutorial | Basic XDP packet program (Columbia EECS6891, ex.3) |
| ★ [`xdp-drop-icmp--libbpf`](xdp-drop-icmp--libbpf/) | libbpf + CO-RE (C) | GPL-3.0 | this repo (curated) | XDP skeleton that drops ICMP/ICMPv6 and counts drops in a map |
| [`xdp-dropworld--kernel-c-tut`](xdp-dropworld--kernel-c-tut/) | plain libbpf C | GPL-2.0/BSD-2-Clause | ebpf-tutorial | Minimal XDP drop program (ACM CSUR tutorial) |
| [`xdp-loadbalancer--libbpf`](xdp-loadbalancer--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | A minimal L4 XDP load balancer that rewrites and redirects packets to backends |
| [`xdp-packet-processing--eunomia`](xdp-packet-processing--eunomia/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf/bpf-developer-tutorial | An XDP program at the driver hook parsing and acting on incoming packets. |
| [`xdp-pktgen-test--libbpf`](xdp-pktgen-test--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | High-performance XDP packet generator using BPF_PROG_TEST_RUN |
| [`xdp-simple-filter--libbpf`](xdp-simple-filter--libbpf/) | libbpf + CO-RE (C) | GPL-3.0 | ebpf_simple_filter | XDP program dropping ICMP with a libbpf loader (Capitole du Libre 2024) |
| [`xdp-tcpdump--libbpf`](xdp-tcpdump--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Captures TCP header information in XDP and streams it to user space |
