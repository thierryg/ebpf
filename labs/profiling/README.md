# Profiling and performance

10 example(s). ★ marks curated, build-tested examples written for this repository (they build with `make` and the shared `common.mk`); the others are organized upstream examples kept with their original build files — see each example's README and LICENSE.

| Example | Toolchain | License | Source | What it shows |
|---|---|---|---|---|
| [`biopattern--libbpf`](biopattern--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Classifies block I/O as random or sequential by tracking request offsets. |
| [`funclatency--libbpf`](funclatency--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Measures kernel/user function latency as a histogram via kprobe/uprobe entry and exit |
| [`hardirqs-softirqs--eunomia`](hardirqs-softirqs--eunomia/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf/bpf-developer-tutorial | Measures time spent in hardirq and softirq handlers, summarized as histograms. |
| [`javagc-usdt--libbpf`](javagc-usdt--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Attaches to JVM USDT probes to measure garbage-collection pause duration. |
| [`memleak--libbpf`](memleak--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Traces allocation/free paths and reports outstanding allocations (memory leaks). |
| [`profile--eunomia-core`](profile--eunomia-core/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf | sampling CPU profiler using perf events and stack traces |
| [`profile--rust`](profile--rust/) | Rust (Aya / libbpf-rs) | MIT | eunomia-bpf/bpf-developer-tutorial | perf_event sampling profiler written in Rust (libbpf-rs), symbolizing stacks with blazesym. |
| [`runqlat--eunomia`](runqlat--eunomia/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf/bpf-developer-tutorial | Measures scheduling (run-queue) latency and records it as a log2 histogram in a map. |
| [`runqlat--eunomia-core`](runqlat--eunomia-core/) | eunomia-bpf (ecc/ecli) | MIT | eunomia-bpf | histogram of scheduler run-queue latency |
| [`wallclock-profiler--libbpf`](wallclock-profiler--libbpf/) | libbpf + CO-RE (C) | MIT | eunomia-bpf/bpf-developer-tutorial | Combined on-CPU and off-CPU wall-clock profiler with a Python front end and flame graphs |
