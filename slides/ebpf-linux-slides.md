---
title: "eBPF on GNU/Linux"
subtitle: "From classic BPF to CO-RE: architecture, kprobes and uprobes, BCC, bpftrace, bpftool, iproute2, libbpf and tools"
author: "Thierry GAYET — LinuX Maine association (linuxmaine.org)"
date: "Training session — November 22, 2025, Le Mans"
---

## Video recording

- The session is streamed **live** and available as a **replay** on YouTube:
  <https://www.youtube.com/watch?v=t9GhBulGNXI>
- Despite prior testing, this is our first live broadcast — thank you for your patience!

## Agenda {.dense}

::: columns
::: column
1. **Introduction** — BPF, cBPF and eBPF, history, ecosystem
2. **Use Cases** — who uses eBPF
3. **Netfilter Hooks** — the Linux network stack
4. **Kprobes and Uprobes** — dynamic instrumentation
5. **eBPF Architecture** — ISA, program types, verifier, maps, helpers, loading, security
6. **Why eBPF?** — programmability of the kernel
7. **Life of a Packet in eBPF**
8. **eBPF Maps**
9. **Hands-on Labs**
:::
::: column
10. **BCC**
11. **bpftrace**
12. **bpftool**
13. **iproute2**
14. **libbpf** — API and data structures
15. **Debugging**
16. **Tools: Kyanos**
17. **Glossary**
18. **Further Reading** — diagrams and links
:::
:::

# I. Introduction

## What do eBPF and BPF stand for?

- **BPF** originally stood for **Berkeley Packet Filter**. Now that eBPF (*extended BPF*) can do far more than filter packets, the acronym no longer makes much sense
- **eBPF** is now considered a **standalone term** that does not really stand for anything
- In the Linux source code the term **BPF** persists, and in tools and documentation **BPF and eBPF** are generally used **interchangeably**
- The original BPF is sometimes called **cBPF** (*classic BPF*) to distinguish it from eBPF

## History

::: columns
::: {.column width="42%"}
![](images/a-ebpf-timeline.jpg)
:::
::: column
- **BPF origins**: initially developed for network packet filtering (**tcpdump** uses classic BPF)
- **2014**: Linux 3.18 introduced the `bpf()` system call — eBPF with limited functionality
- **2016**: Linux 4.4 brought a more complete eBPF feature set
- **Today**: eBPF is used in many high-profile projects (e.g. **Cilium** for networking, **Tracee** for runtime security and observability)
:::
:::

## Key dates {.dense .tight}

| Year | Milestone |
|---|---|
| **1992** | BPF paper (McCanne & Jacobson, Lawrence Berkeley Laboratory) — classic BPF in BSD, later in Linux |
| **2014** | eBPF interpreter merged into the kernel (**3.15**); `bpf()` system call exposes eBPF to user space (**3.18**) |
| **2015** | eBPF programs can be attached to **kprobes** (**4.1**) |
| **2016** | **XDP**, eXpress Data Path (**4.8**) |
| **2017** | eBPF becomes a kernel subsystem of its own |
| **2018** | **BTF** (BPF Type Format) is added (**4.18**) |
| **2020** | **GCC** can compile eBPF programs (GCC 10) |
| **2021** | Creation of the **eBPF Foundation** (Linux Foundation) |
| **2024** | The eBPF instruction set is published as **RFC 9669** |

Talk on the history of eBPF: <https://www.youtube.com/watch?v=Wb_vD3XZYOA>

## The logo

::: columns
::: column
- The **bee** is the official eBPF logo, created by **Vadim Shchekoldin**. At the first eBPF Summit, a vote named the bee **eBee**: <https://ebpf.io/summit-2020.html> (day 1 and day 2: full replays and recaps)
- eBPF Slack: <https://slack.cilium.io/>
- For acceptable uses of the logo, see the **Linux Foundation Brand Guidelines**: <https://linuxfoundation.org/brand-guidelines/>
:::
::: {.column width="30%"}
![](images/a-ebee-logo.jpg)
:::
:::

## What is eBPF? {.dense}

::: columns
::: column
- eBPF is a revolutionary technology, born in the Linux kernel, that runs programs in a **sandboxed environment** with the **privileges of the operating system kernel**. It is used to **safely and efficiently extend the capabilities of the kernel**, without changing kernel source code or loading kernel modules
- The operating system has always been the ideal place to implement **observability, security and networking**, because the kernel has a privileged view to oversee and control the whole system. But the kernel is hard to evolve, given its central role and its high requirements for stability and security: innovation at the OS level has been slower than in user applications
:::
::: {.column width="50%"}
![](images/a-ebpf-overview.jpg)

::: credit
Diagram: ebpf.io
:::
:::
:::

## Introduction: BPF, eBPF and cBPF

- **BPF** (Berkeley Packet Filter) is originally a **virtual machine in kernel space**, designed to filter network packets efficiently, without copying every packet to user space
- Over time, BPF evolved:
  - **cBPF** → *classic BPF*: the historical version, used for network packet filtering (tcpdump, libpcap)
  - **eBPF** → *extended BPF*: a generalized, modernized version, turned into a **programmable platform** for the Linux kernel
- Today eBPF is a **full kernel subsystem**, offering a **secure sandbox** to run dynamically **verified** code in the kernel — without writing a kernel module

## User space, system calls and the kernel {.image}

![](images/a-userspace-kernel.jpg)

## Classic BPF (cBPF)

### Historical context

- Classic BPF appeared in the **early 1990s** (in BSD, then in Linux). It was designed to:
  - let **tcpdump**, **Wireshark** and **libpcap** filter packets directly **in the kernel**
  - avoid passing **every** packet up to user space

### Execution model

- A register virtual machine with an **accumulator + index** (registers **A** and **X**)
- A **scratch memory of 16 words**
- A small instruction set: load/store, arithmetic, jump, return

## Classic BPF: a filter example {.code}

```sh
tcpdump -dd "tcp port 80"
```

Produces cBPF bytecode (excerpt):

```c
{ 0x28, 0, 0, 0x0000000c },  // load the EtherType
{ 0x15, 0, 9, 0x00000800 },  // jump if IPv4
...
{ 0x6,  0, 0, 0x00040000 },  // accept the packet (snap length)
{ 0x6,  0, 0, 0x00000000 },  // drop the packet
```

The kernel runs this code to decide whether a packet must be passed up to the capturing socket or not. `tcpdump -d` prints the same program in human-readable form.

## Limitations of classic BPF

- Only **2 registers** (A and X), 32 bits wide
- **Limited program size** (`BPF_MAXINSNS` = 4096 instructions on Linux)
- **Restricted to network filtering**: no access to other kernel subsystems
- No maps, no helper functions, no way to keep state between packets

## eBPF: the vision

Introduced in **2014** (Linux **3.18** for the `bpf()` system call), eBPF turns BPF into a **general-purpose virtual machine** for the Linux kernel, with:

- a **64-bit** instruction set
- **11 registers** (R0–R10)
- **static verification** by the kernel **verifier**
- **integration into many subsystems**: networking, security, observability, scheduling, …

## eBPF: architecture {.code}

```text
User space
    |  bpf() system call
    v
+-------------------------------------------------+
| Load the eBPF program                           |
| + attach it to a kernel hook                    |
| + maps (shared key/value storage)               |
+-------------------------------------------------+
    |
    v
Kernel space
    -> eBPF verifier
    -> eBPF JIT -> native code (x86_64, arm64, ...)
    -> execution in the chosen context (hook)
```

## Running sandboxed programs on kernel events {.dense}

::: columns
::: {.column width="55%"}
![](images/a-xdp-network-stack.jpg)
:::
::: column
eBPF lets you run **small, sandboxed programs in response to kernel events**. Historically BPF filtered network packets; eBPF attaches programs to a wide range of events — system calls, function entry/exit, kernel tracepoints, user-level function calls, network events, and more — **without modifying or recompiling the kernel**.
:::
:::

## Core components: programs, verifier, JIT and maps {.shot}

![](images/a-core-components.jpg)

## Typical workflow

::: columns
::: {.column width="48%"}
![](images/a-typical-workflow.jpg)
:::
::: column
1. **Write** the code in C (or Go/Rust with eBPF tooling)
2. **Compile** it to eBPF bytecode with clang (or GCC, or a specialized library)
3. **Load** the bytecode into the kernel from a user-space program, using a library such as **libbpf** or **libbpfgo**
4. **Attach** the program to the desired hook (system call, kprobe, tracepoint, …)
5. **Observe** data or **enforce** policies in real time!
:::
:::

## eBPF: the instruction set

- **64-bit RISC-like ISA**:
  - registers **R0–R10** (R10 = read-only frame pointer)
  - arithmetic, logic, branch and function-call operations
  - calls to kernel **helper functions** via `BPF_CALL`
- The program is **verified statically** before it runs:
  - no infinite loop
  - no illegal memory access
  - no invalid pointer

## eBPF maps: shared data structures

- eBPF introduces **maps**: key/value data structures accessible **both from the kernel and from user space**

::: columns
::: column
Map types (excerpt):

- `BPF_MAP_TYPE_HASH`
- `BPF_MAP_TYPE_ARRAY`
- `BPF_MAP_TYPE_PERF_EVENT_ARRAY`
- `BPF_MAP_TYPE_RINGBUF`
- `BPF_MAP_TYPE_LRU_HASH`
- `BPF_MAP_TYPE_PROG_ARRAY` (to chain programs with tail calls)
:::
::: column
Declaration in C (libbpf BTF-style syntax):

```c
struct {
    __uint(type, BPF_MAP_TYPE_HASH);
    __type(key, u32);
    __type(value, long);
    __uint(max_entries, 1024);
} my_map SEC(".maps");
```
:::
:::

## eBPF hook points

eBPF programs can be attached to many points in the kernel:

| Category | Example hooks | Main use |
|---|---|---|
| **Networking** | XDP, tc, sockops | Filtering, redirection, QoS |
| **Security** | LSM hooks | Dynamic access control |
| **Tracing** | kprobe, tracepoint, perf_event | Observability, metrics |
| **User space** | uprobes | Application profiling |
| **Scheduler / resources** | cgroup, sched (sched_ext) | Accounting, resource control, custom scheduling |

## cBPF vs. eBPF at a glance {.dense .tight}

| Criterion | cBPF | eBPF |
|---|---|---|
| **ISA** | 32-bit | 64-bit |
| **Registers** | 2 (A, X) | 11 (R0–R10) |
| **Maximum program size** | 4096 instructions | 4096 (unprivileged); 1 million verified instructions (privileged, since 5.2) |
| **Verifier** | Basic checks | Formal analysis (control flow, pointer tracking, bounds) |
| **Application domains** | Network filtering | Tracing, security, observability, networking, scheduling, … |
| **Data access** | Packets only | Controlled kernel memory + shared maps |
| **JIT** | Yes (cBPF is converted to eBPF) | Yes (multi-architecture, optimized) |
| **Status** | Legacy, kept for compatibility | Actively developed (mainline Linux) |

## The eBPF ecosystem: tools and languages

::: columns
::: column
### User-space tools

- **bcc** (BPF Compiler Collection) — Python/C++ API to write eBPF programs dynamically
- **libbpf** — the official C library
- **bpftool** — the official CLI (`bpftool prog show`, `bpftool map dump`)
- **bpftrace** — high-level tracing language inspired by DTrace
:::
::: column
### Supported languages

- **C** (LLVM/Clang or GCC → ELF `.o`)
- **Rust** (Aya, libbpf-rs; redbpf is no longer maintained)
- **Go** (cilium/ebpf, libbpfgo)
- **Python** (via bcc)
:::
:::

## The eBPF ecosystem: projects

Examples of projects built on eBPF:

- **Cilium** — networking, security and observability for Kubernetes
- **Falco** — runtime threat and intrusion detection
- **bcc tools / bpftrace** — observability
- **Katran** (Meta) — XDP/eBPF-based layer 4 load balancer
- **systemd, Docker, Kubernetes** — integrate eBPF hooks (cgroup device and network filters, IP accounting, …)

## eBPF and security

- eBPF is **sandboxed**:
  - **full static verification** before loading
  - no arbitrary function calls (only helpers and allowed kfuncs)
  - no direct access to kernel memory
- Loading is **controlled by capabilities**: `CAP_BPF` (since Linux 5.8, with `CAP_PERFMON` / `CAP_NET_ADMIN` depending on the program type), or `CAP_SYS_ADMIN`
- The kernel **verifier** is the critical building block: it is designed to guarantee that a program **cannot crash the kernel**, even if the code is malicious

::: warn
The verifier is complex software: verifier bugs have led to privilege-escalation CVEs. This is one reason why most distributions disable unprivileged eBPF (`kernel.unprivileged_bpf_disabled`).
:::

## cBPF and eBPF in the kernel

- **cBPF** is still supported for **compatibility** (`SO_ATTACH_FILTER`, seccomp filters)
- The kernel **automatically converts** cBPF filters to eBPF internally, then JIT-compiles them
- Modern paths (**tc**, **XDP**, **kprobes**, **LSM**…) use **eBPF exclusively**

## Typical use cases

| Domain | Example |
|---|---|
| **Networking** | XDP firewall, load balancing, DDoS mitigation |
| **Security** | Dynamic auditing, sandboxing, LSM |
| **Observability** | Tracing system calls, latency, I/O |
| **Monitoring** | CPU, memory and network profiling |
| **Performance** | Dynamic optimization via kernel hooks |

## `man bpf`: restricted C

```text
$ man bpf
```

- eBPF programs can be written in a **restricted C** that is compiled (with clang) into eBPF bytecode
- The man page lists features omitted from this restricted C:
  - loops
  - global variables
  - variadic functions
  - floating-point numbers
  - passing structures as function arguments

::: tip
This part of the man page is dated: **bounded loops** are accepted since Linux 5.3, **global variables** since 5.2, and **BPF-to-BPF function calls** since 4.16. Floating point and variadic functions are still unavailable.
:::

## `man bpf`: helpers and maps

- **Helper functions** are used by eBPF programs to interact with the system or with the context they run in, for example to print debug messages or get information:
  - `bpf_trace_printk()`
  - `bpf_get_current_uid_gid()`
  - …
- **Maps** are a generic data structure to store different kinds of data
- They allow data sharing **between eBPF programs** in the kernel, and **between the kernel and user-space applications**

# II. Use Cases

## How eBPF is used {.dense}

- eBPF is a **game changer**: developers can run **sandboxed programs in the kernel**, and thereby add new capabilities to the operating system running on a machine
- The OS guarantees the **safety** of these programs thanks to the **verifier**, and **native execution speed** thanks to a **JIT** compiler
- As a result, a wave of eBPF-based projects appeared, covering a wide range of use cases, especially **next-generation networking, observability and security**
- Today eBPF is widely used to:
  - provide high-performance **networking and load balancing** in modern data centers and cloud-native environments
  - extract fine-grained **security observability** data at low overhead
  - help developers **trace applications**
  - provide insights for **performance troubleshooting**
  - **preventively secure** applications and container runtimes, and much more
- The possibilities are endless, and the innovation eBPF unlocks has only just begun

## Who uses eBPF? Networking and load balancing {.xdense .tight}

| Organization | How it uses eBPF |
|---|---|
| **Meta** | Processes and load-balances every packet coming into its data centers (Katran, XDP) |
| **Google** | Security auditing, packet processing and performance monitoring |
| **Netflix** | Network insights at large scale |
| **Cloudflare** | Network security, performance monitoring and network observability |
| **Alibaba** | Networking in its cloud, through Cilium |
| **S&P Global** | Networking across multiple clouds and on premises, through Cilium |
| **Ikea** | Networking and load balancing in its private cloud, through Cilium |
| **Sky** | Cloud networking, through Cilium |
| **Wildlife Studios** | High-performance game networking, through Cilium |
| **Bell Canada** | Modernizing telco networking with SRv6 |
| **Walmart** | Edge cloud load balancing |
| **Seznam**, **Trip.com**, **Yahoo** | Load balancing (and performance analysis at Yahoo) |
| **Red Hat**, **LINE** | Load balancing and tracing in their private clouds |
| **Wikimedia Foundation** | Liberica, a load balancer supporting several forwarding planes including Katran |
| **The New York Times** | Networking |
| **Samsung** | Networking on its Android devices |
| **F5** | BIG-IP integration with the Cilium VTEP feature |
| **free5GC** | Lower data-plane latency on Kubernetes deployments |

::: credit
Source: eBPF case studies, <https://ebpf.io/case-studies/>
:::

## Who uses eBPF? Observability and performance {.xdense .tight}

| Organization | How it uses eBPF |
|---|---|
| **Android** | Monitoring network usage, power and memory profiling |
| **Microsoft** | Observability and inspection of processes within Kubernetes |
| **DoorDash** | Kernel-level monitoring with BPFAgent |
| **Datadog** | Networking and security in its SaaS product |
| **ByteDance** | System tracing |
| **LinkedIn** | Infrastructure observability |
| **Palantir** | Debugging networking problems |
| **Cruise**, **DigitalOcean** | Monitoring GPU performance |
| **Canopus Networks** | "SuperNetflow", an observability pipeline that monitors and classifies traffic at scale |
| **Rakuten Mobile** | Anomaly detection and security in cloud-native telecom networks |
| **Sysdig** | High-performance system call tracing, container-aware troubleshooting, security auditing |
| **Odigos** | Automatic instrumentation of any application, including context propagation |
| **Akita**, **Levo**, **Akto** | API observability, discovery, documentation and monitoring |
| **groundcover** | Application performance monitoring in cloud-native environments |
| **Kodem** | Application visibility and runtime intelligence |
| **Attribute** | Real-time cloud cost visibility and attribution without tagging |
| **Traceable** | Enhanced data collection |
| **Helios** | Runtime analysis for observability and security |

::: credit
Source: eBPF case studies, <https://ebpf.io/case-studies/>
:::

## Who uses eBPF? Security {.xdense .tight}

| Organization | How it uses eBPF |
|---|---|
| **Apple** | Kernel security monitoring, through Falco |
| **Shopify** | Intrusion detection, through Falco |
| **Capital One** | Securing its cloud infrastructure |
| **SentinelOne** | Detecting and responding to runtime threats such as ransomware and zero-day exploits in real time |
| **Aqua Security** | Runtime detection and forensics (Tracee) |
| **Wiz** | Real-time threat detection and monitoring in cloud workloads |
| **ThreatX** | Securing the runtime environment and blocking runtime threats in real time |
| **Core Tech** | Filtering unwanted traffic and mitigating DDoS attacks |
| **Flow Security** | Analyzing data in motion: discovery, classification, risk management, data violation detection |
| **Qpoint** | Monitoring and securing outbound traffic to third-party APIs |
| **Protect AI** | Securing LLM applications in production, with real-time threat detection and response |
| **Upwind Security** | Deep, real-time cloud security at scale |
| **Cycode** | CI/CD security |
| **Exein** | Open-source runtime security framework for IoT |
| **Ant Group** | Cloud-native security platform: vulnerability live-patching and anomaly detection |
| **Isovalent** | Enterprise networking, observability and security (Cilium, Tetragon) |

::: credit
Source: eBPF case studies, <https://ebpf.io/case-studies/>
:::

# III. Netfilter Hooks

## The Linux kernel network stack {.dense}

The Linux network stack follows a **layered model** similar to the OSI model, with Linux-specific adaptations. An incoming packet goes through several layers before it reaches user-space applications:

- **Physical layer**: handled by the network interface card (**NIC**) drivers, which receive the packets
- **Link layer**: Ethernet frames and addressing
- **Network layer**: IP packets and routing
- **Transport layer**: TCP/UDP connections and their reliability
- **Socket interface**: connects the kernel network stack to user-space applications

eBPF can plug into **several points** of this stack, which gives unprecedented control over packet processing.

## The OSI model {.dense .tight}

| # | Layer | Role | Data unit | Group |
|---|---|---|---|---|
| 7 | **Application** | Access to network services; the layer closest to the user | Data | Upper (host) layers |
| 6 | **Presentation** | Encoding, encryption and compression of data | Data | Upper (host) layers |
| 5 | **Session** | Establishes and manages sessions between applications; inter-host communication | Data | Upper (host) layers |
| 4 | **Transport** | End-to-end connections and flow control (TCP) | Segment | Upper (host) layers |
| 3 | **Network** | Path determination and logical addressing (IP) across networks | Packet | Media (hardware) layers |
| 2 | **Data link** | Physical addressing on the local link (MAC and LLC) | Frame | Media (hardware) layers |
| 1 | **Physical** | Binary transmission: signal encoding, cabling, connectors | Bit | Media (hardware) layers |

## The Linux kernel network stack {.image}

![](images/a-linux-network-stack.jpg)

## Packet flow in Netfilter and general networking {.image}

![](images/a-netfilter-packet-flow.jpg)

::: credit
Diagram: Jan Engelhardt, "Packet flow in Netfilter and General Networking" (CC BY-SA)
:::

## Netfilter hooks and iptables chains {.dense .tight}

| Netfilter hook | iptables chain | Description |
|---|---|---|
| `NF_IP_PRE_ROUTING` | PREROUTING | Triggered when a packet arrives on the network interface, **before** any routing decision |
| `NF_IP_LOCAL_IN` | INPUT | Triggered when the packet's destination IP address matches **this machine** |
| `NF_IP_FORWARD` | FORWARD | Triggered when the packet is destined for **another host** and must be forwarded |
| `NF_IP_LOCAL_OUT` | OUTPUT | Triggered when a packet **originating from this machine** is leaving it |
| `NF_IP_POST_ROUTING` | POSTROUTING | Triggered when **any** packet (whatever its origin) is leaving the machine |

Modern kernels name them `NF_INET_*` (shared by IPv4 and IPv6). Since Linux 6.4, eBPF programs can attach directly to these hooks (`BPF_PROG_TYPE_NETFILTER`).

## Netfilter hook points {.image}

![](images/a-netfilter-hook-points.jpg)

## Routing between interfaces and applications {.image}

![](images/a-netfilter-routing.jpg)

## A packet's path through the kernel functions {.image}

![](images/a-kernel-packet-path.jpg)

# IV. Kprobes and Uprobes

## Kprobes and uprobes

- **Kprobes** and **uprobes** are two key Linux kernel mechanisms for **dynamic instrumentation**, in **kernel space** and **user space** respectively
- They are an extremely powerful approach to **debugging, tracing and performance analysis**, without recompiling or modifying the source code of the system or of the applications
- They are widely used for analysis, diagnostics and monitoring on Linux — the next slides show concrete examples in various professional and technical contexts

## Kprobes: dynamic kernel instrumentation {.dense}

- A **kprobe** (*kernel probe*) dynamically inserts a probe at (almost) **any address or function of the kernel**, to intercept execution at that point and run custom code. You can monitor kernel behavior, analyze the root cause of bugs or collect detailed statistics — without modifying the kernel or rebooting
- When a kprobe is armed on an address, the instruction there is **replaced by a breakpoint instruction**. When the CPU reaches it, an **exception** is raised and the user-defined handlers are called: a `pre_handler` runs **before** the probed instruction, a `post_handler` **after** it
- Kprobes rely on structures (`struct kprobe`) that define the address to instrument and the callbacks (pre, post, fault)
- `register_kprobe()` registers a probe dynamically from a kernel module
- Variants: **kretprobes** trace function **returns**. (**Jprobes**, which captured function arguments, were removed in Linux 4.15.)
- **Use cases**: kernel bug diagnosis, performance analysis, fine-grained tracing of the system's internal behavior

## Kprobe examples {.dense}

- **Tracing system calls or kernel functions**: instrument critical functions such as `kernel_clone()` (formerly `do_fork()`), `do_sys_openat2()` or `vfs_write()` to collect context on system events — files being opened and closed, processes being created
- **Kernel debugging and performance analysis**: probe a function such as `kfree()` to observe memory management (allocation/release), diagnose memory leaks or study access patterns
- **Event counting and profiling**: place kprobes on scheduler routines to analyze latencies or count how often a function runs (e.g. task scheduling)
- **Security monitoring**: arm probes on sensitive kernel points to detect suspicious or unauthorized behavior, such as module loading or ACL changes by an unprivileged process

::: tip
Kernel function names change between versions, and some functions are inlined or marked `notrace`: check `/sys/kernel/tracing/available_filter_functions` (or `/proc/kallsyms`) on the target kernel.
:::

## Execution with a kprobe {.image}

![](images/a-kprobe-execution.jpg)

`int3` hit → `kprobe_handler` calls the **pre-handler** and sets up single-stepping → the probed instruction is **single-stepped** → `do_debug` exception → `post_kprobe_handler` calls the **post-handler** and resumes execution at the next instruction.

## Kprobe handling on arm64 {.image}

![](images/a-kprobe-arm64-exception.jpg)

## Kprobe example (1/3): arming a probe {.code .dense}

A minimal, ready-to-use example: trace kernel calls to the function that opens files, with the **ftrace dynamic events** interface (as root).

```sh
# x86_64: the first arguments are in %di, %si, %dx, %cx...
echo 'p:myprobe do_sys_openat2 dfd=%di filename=+0(%si):string' \
  >> /sys/kernel/tracing/kprobe_events
```

- `p:` → probe on function **entry** (kprobe); `r:` would be a return probe
- `myprobe` → name given to the event
- `do_sys_openat2` → kernel function to instrument (it handles `open()`, `openat()` and `openat2()`)
- `dfd`, `filename` → arguments to fetch; `+0(%si):string` dereferences the pointer and reads a string

::: tip
The kernel documentation example `do_sys_open dfd=%ax filename=%dx flags=%cx mode=+4($stack)` uses the **x86-32** register convention. On x86_64 use `%di %si %dx %cx %r8 %r9`, or the portable `$arg1`, `$arg2`… syntax (kernel ≥ 4.20).
:::

## Kprobe example (2/3): watching events live {.code}

Enable the event and read the trace buffer:

```sh
echo 1 > /sys/kernel/tracing/events/kprobes/myprobe/enable
cat /sys/kernel/tracing/trace_pipe
```

- Every time **any process** opens a file, a line appears in `trace_pipe` with the arguments of the call: the directory descriptor, the file name, …
- Tip: with `sudo`, redirections run in **your** shell, not as root — use `sudo sh -c 'echo 1 > …'` or `echo 1 | sudo tee …`

## Kprobe example (3/3): cleaning up {.code}

Disable the event, then remove the kprobe:

```sh
echo 0 > /sys/kernel/tracing/events/kprobes/myprobe/enable
echo '-:myprobe' >> /sys/kernel/tracing/kprobe_events
```

This traces file-open activity in the kernel **dynamically, without modifying it** — extremely useful for kernel debugging, auditing or live system profiling.

## Uprobes: dynamic user-space instrumentation {.dense}

- A **uprobe** (*user-space probe*) applies the same dynamic instrumentation to **user-space binaries**: it intercepts the execution of any instruction or function of a user process, on the fly
- To arm a uprobe you specify the **inode** (binary file), the **offset** to instrument, and the actions to run at the breakpoint. A breakpoint is inserted in the memory page that maps the binary; at run time the exception is caught, the user-defined handlers run, and normal execution resumes
- Uprobes are particularly effective for tracing dynamic and multithreaded applications — even unrelated processes, since the probe applies to **every process mapping that file**
- Uprobes are registered and removed dynamically, through tools such as **perf**, the tracefs interface, or eBPF front ends (**bcc**, **bpftrace**, **libbpf**)
- Uprobes are essential to **correlate kernel and user space** in modern debugging: user function performance, reverse engineering, fine-grained tracing, application behavior analysis

## Uprobe examples {.dense}

- **Tracing user functions**: put a uprobe on bash's `readline()` to log every command typed in a shell — useful for auditing or reverse engineering
- **Instrumenting OpenSSL**: attach uprobes to `SSL_read()` and `SSL_write()` to capture TLS messages and get the **decrypted** data of network exchanges — for network diagnostics or data exfiltration detection
- **Application performance profiling**: count how many times a specific function runs in a C/C++ application (or in the runtime of Java and Python programs) to find bottlenecks; instrument entry and return points to measure execution time
- **Debugging and software validation**: combine uprobes with **perf** to analyze calls to critical functions and their context in real time, without modifying or recompiling the target software

## Uprobe example (1/4): finding the function offset {.code}

Goal: observe every command line typed in **bash** by arming a **uretprobe** (probe on function **return**) on `readline`, to read its return value — without modifying bash.

Locate `readline` in `/bin/bash` with `nm`, `objdump` or GDB:

```text
$ nm -D /bin/bash | grep ' readline$'
# or
$ gdb /bin/bash
(gdb) p readline
$1 = {<text variable, no debug info>} 0xd5690 <readline>
```

In this example, the offset of `readline` is **0xd5690**.

::: tip
uprobe offsets are **file offsets**. For a PIE binary such as bash, the symbol value usually equals the file offset of `.text`; otherwise compute `vaddr − segment vaddr + segment file offset` (`readelf -lW`). Tools such as bpftrace do this for you.
:::

## Uprobe example (2/4): defining the probe {.code}

Declare the probe in `/sys/kernel/tracing/uprobe_events` (as root):

```sh
echo 'r:bashReadline /bin/bash:0xd5690 cmd=+0($retval):string' \
  >> /sys/kernel/tracing/uprobe_events
```

- `r:` → a **uretprobe** (on return from `readline`)
- `bashReadline` → name of the probe (arbitrary)
- `/bin/bash:0xd5690` → binary and offset to probe
- `cmd=+0($retval):string` → read the string returned by `readline`

## Uprobe example (3/4): capturing the results {.code}

Enable the capture:

```sh
echo 1 > /sys/kernel/tracing/events/uprobes/bashReadline/enable
```

Then watch the events in the trace buffer:

```sh
cat /sys/kernel/tracing/trace_pipe
```

Every line typed in **any** bash process produces a trace line whose `cmd` field contains the command entered.

## Uprobe example (4/4): cleaning up {.code}

Disable and remove the probe:

```sh
echo 0 > /sys/kernel/tracing/events/uprobes/bashReadline/enable
echo '-:bashReadline' >> /sys/kernel/tracing/uprobe_events
```

This shows the power of uprobes: **live instrumentation of user functions** for auditing, debugging or reverse engineering — without recompiling the target software or noticeably interrupting the service.

## Kprobes and uprobes: common ground

- Both mechanisms work by inserting a **software breakpoint** (which raises an exception), **saving/restoring** the CPU state, and running **custom callbacks**
- They rely on search trees and dedicated structures to store and look up multiple probes and their handlers
- They are compatible with many modern observability and tracing tools: **ftrace, perf, eBPF, SystemTap**…
- Kprobes and uprobes are therefore a **foundation** for instrumentation, analysis and advanced software engineering on Linux, combining power, flexibility and very low disturbance of the instrumented system

## Kprobe vs. uprobe: examples

| Use | Kprobe (kernel) | Uprobe (user space) |
|---|---|---|
| **Memory tracking** | Instrument `kmalloc` / `kfree` | Trace `malloc` / `free` in libc or C/C++ applications |
| **Profiling** | Analyze calls to `schedule()` | Analyze business functions in C, Python or Java programs |
| **Security monitoring** | Log kernel module loading | Hook OpenSSL network functions |
| **Auditing / scripting** | Trace file accesses in the kernel | Record shell commands (`readline`) |

These examples show how kprobes and uprobes adapt to monitoring, auditing, profiling and dynamic tracing on Linux, while preserving the stability and performance of the instrumented system.

## Attaching eBPF programs to kprobes and uprobes {.dense}

- **Kprobes** attach eBPF programs to **kernel functions**; **uprobes** attach eBPF programs to functions of **user-space applications**
- Example: trace every call to `main` in the user-space application `my_app`
- Optional: declare the probe point with **perf** (this creates a tracefs uprobe event, usable by perf and by tracepoint-based tools):

```sh
sudo perf probe -x /path/to/my_app main
```

- With **libbpf**, no prior declaration is needed: the eBPF program names the binary and the function in its section name, and libbpf creates the uprobe when attaching:

```c
SEC("uprobe//path/to/my_app:main")
int trace_my_app_main(struct pt_regs *ctx)
{
    bpf_printk("my_app's main function is called!\n");
    return 0;
}
```

## Kprobes and uprobes: good practices

- The program runs **at every call** of `main` by the traced binary; `bpf_printk()` writes to `/sys/kernel/tracing/trace_pipe` (formerly `/sys/kernel/debug/tracing/trace_pipe`)
- Uprobes work on **symbols found in the binary** (or shared library): make sure the function exists and was not **inlined** or stripped
- The binary must be **available locally** so that the tools can read its symbols
- You can **filter** on PIDs or other conditions (libbpf `bpf_uprobe_opts.pid`, or tests in the eBPF program)
- To view the output, read `trace_pipe`, or use **bpftool** (`bpftool prog tracelog`) or **bpftrace** for more flexibility

# V. eBPF Architecture

## eBPF in one slide

- **"Extended BPF"**, the evolution of the Berkeley Packet Filter
- A **"virtual machine" inside the kernel**, which runs user-supplied programs directly in kernel space:
  - **without** modifying or rebooting the kernel
  - **safely** (it cannot hang or crash the kernel)
  - almost **anywhere** in the kernel
- **Event-driven**
- Many building blocks: a dedicated **ISA**, kernel **helper functions**, a **pseudo-filesystem** (bpffs), a dedicated **system call**, and **offload** mechanisms

## eBPF: beyond networking

- Initially developed for **networking** applications
- Increasingly used in other areas: **system monitoring, debugging, profiling, security**…
- A few (simple) examples:
  - a program attached to a **network interface** that filters and/or redirects traffic
  - a program attached to the **open** system call to watch every access to a specific file on the system
  - a program attached to **malloc** and **free** in your C library, to build a custom **memory leak detector**
  - a custom **CPU scheduler**! (see **sched_ext**, merged in Linux 6.12: <https://www.kernel.org/doc/html/latest/scheduler/sched-ext.html>)

## eBPF projects

- **Tracing, profiling**: BCC, bpftrace, pwru
- **Network infrastructure**: Cilium, Calico
- **Monitoring, security**: Tetragon, Falco
- More examples: <https://ebpf.io>

![](images/a-bcc-cilium-falco.jpg)

*This talk is not about a specific solution, but about eBPF in general.*

## Life cycle of an eBPF program {.image}

![](images/a-program-lifecycle.jpg)

## The eBPF ISA

- eBPF defines its own **virtual instruction set**, with specific instructions and registers
- These are the instructions **interpreted and executed** by the eBPF virtual machine inside the kernel (or translated by the JIT)
- An eBPF program must therefore be made of these instructions to run in the kernel
- Standardization: see **RFC 9669** — <https://datatracker.ietf.org/doc/rfc9669/>

## The eBPF ISA: registers and instructions

::: columns
::: column
### Registers and calling convention

| Register(s) | Convention |
|---|---|
| **R0** | Function return value |
| **R1–R5** | Function arguments |
| **R6–R9** | Callee-saved registers |
| **R10** | Read-only frame pointer |
:::
::: column
### A simple instruction set

- **Load/store**: `LD`, `LDX`, `ST`, `STX`…
- **Arithmetic**: `ADD`, `SUB`, `MUL`, `DIV`, `OR`…
- **Jumps**: `JEQ`, `JGT`, `JNE`, `CALL`, `EXIT`…

Instructions are either **interpreted** at run time or translated into **native instructions** (**JIT**).
:::
:::

## A simple program {.code}

```text
 0: (b7) r0 = 1                        10: (b7) r0 = 2
 1: (79) r2 = *(u64 *)(r1 +8)          11: (55) if r4 != 0x8 goto pc+7
 2: (79) r1 = *(u64 *)(r1 +0)          12: (bf) r3 = r1
 3: (bf) r3 = r1                       13: (07) r3 += 34
 4: (07) r3 += 14                      14: (b7) r0 = 1
 5: (2d) if r3 > r2 goto pc+13         15: (2d) if r3 > r2 goto pc+3
 6: (71) r3 = *(u8 *)(r1 +12)          16: (71) r1 = *(u8 *)(r1 +23)
 7: (71) r4 = *(u8 *)(r1 +13)          17: (15) if r1 == 0x1 goto pc+1
 8: (67) r4 <<= 8                      18: (b7) r0 = 2
 9: (4f) r4 |= r3                      19: (95) exit
```

What does it do? The next slide shows the same code with its C source.

## A simple program: dropping ICMP packets {.xcode}

::: columns
::: column
```text
int drop_icmp(struct xdp_md * xdp):
; int drop_icmp(struct xdp_md *xdp)
0: (b7) r0 = 1
; void *data_end = (void *)(long)xdp->data_end;
1: (79) r2 = *(u64 *)(r1 +8)
; void *data = (void *)(long)xdp->data;
2: (79) r1 = *(u64 *)(r1 +0)
; if (eth + 1 > data_end)
3: (bf) r3 = r1
4: (07) r3 += 14
; if (eth + 1 > data_end)
5: (2d) if r3 > r2 goto pc+13
; if (eth->h_proto != bpf_htons(ETH_P_IP))
6: (71) r3 = *(u8 *)(r1 +12)
7: (71) r4 = *(u8 *)(r1 +13)
8: (67) r4 <<= 8
9: (4f) r4 |= r3
```
:::
::: column
```text
10: (b7) r0 = 2
; if (eth->h_proto != bpf_htons(ETH_P_IP))
11: (55) if r4 != 0x8 goto pc+7
; if (ip + 1 > data_end)
12: (bf) r3 = r1
13: (07) r3 += 34
14: (b7) r0 = 1
; if (ip + 1 > data_end)
15: (2d) if r3 > r2 goto pc+3
; if (ip->protocol != IPPROTO_ICMP)
16: (71) r1 = *(u8 *)(r1 +23)
17: (15) if r1 == 0x1 goto pc+1
18: (b7) r0 = 2
; }
19: (95) exit
```
:::
:::

`r0 = 1` is `XDP_DROP`, `r0 = 2` is `XDP_PASS`; offset 12 is the EtherType, offset 23 (14 + 9) the IP protocol field.

## Program types and attach points

- eBPF programs run on **events generated by the kernel**
- Different kinds of places in the kernel generate events:
  - a **static tracepoint** defined by the kernel (see `/sys/kernel/tracing/available_events`)
  - an arbitrary **kprobe**
  - **security events** (LSM)
  - a packet received by the kernel **network stack**
  - a packet received at the **network driver** level (XDP)
  - and many more: see `bpf_attach_type` — <https://elixir.bootlin.com/linux/latest/ident/bpf_attach_type>

## Program types and their context {.dense}

- A given attach type can only be used with a given **program type**. See `bpf_prog_type` and the libbpf program types documentation
- The program type defines the **data passed as input** (the *context*) to the eBPF program when it is invoked. For example:
  - a `BPF_PROG_TYPE_TRACEPOINT` program receives a structure with all the data the targeted tracepoint reports to user space
  - a `BPF_PROG_TYPE_SCHED_CLS` program (used to implement **packet classifiers**) receives a `struct __sk_buff`, the kernel's representation of a socket buffer
  - a `BPF_PROG_TYPE_XDP` program receives a `struct xdp_md` context representing the **raw packet** received on the network card
- The context of each program type is listed in `include/linux/bpf_types.h`

::: credit
<https://elixir.bootlin.com/linux/latest/ident/bpf_prog_type> · <https://www.kernel.org/doc/html/latest/bpf/libbpf/program_types.html> · <https://elixir.bootlin.com/linux/latest/ident/__sk_buff> · <https://elixir.bootlin.com/linux/latest/ident/xdp_md> · <https://elixir.bootlin.com/linux/latest/source/include/linux/bpf_types.h>
:::

## Return value of an eBPF program

- eBPF can **change the behavior of the kernel** at run time
- This is usually done through the program's **return value**, whose meaning depends on the program type:
  - **XDP** programs return `XDP_PASS` to let a packet continue through the kernel, or `XDP_DROP` to drop it (also `XDP_TX`, `XDP_REDIRECT`, `XDP_ABORTED`)
  - **`BPF_MODIFY_RETURN`** (fmod_ret) programs can override the traced function and supply an arbitrary return value
  - **LSM** programs allow or deny an operation (file open, kernel module load, process attribute change…) by returning `0` or `-EPERM`

## Dropping ICMP packets: the program type

```c
#include <linux/bpf.h>
#include <bpf/bpf_helpers.h>

SEC("xdp")
int drop_icmp(struct xdp_md *xdp)
{
        [...]

        return XDP_DROP;
}
```

| Program type | Attach type | ELF section |
|---|---|---|
| `BPF_PROG_TYPE_XDP` | `BPF_XDP_CPUMAP` | `xdp/cpumap` |
| | `BPF_XDP_DEVMAP` | `xdp/devmap` |
| | `BPF_XDP` | `xdp` |

The **ELF section name** (`SEC("xdp")`) tells libbpf which program type and attach type to use.

## The verifier

- **Every program** must be validated by the **verifier** before it is accepted into the kernel
- It prevents programs from **corrupting the kernel** at run time
- It works by **analyzing the submitted program** and checking it against a set of rules:
  - it must **terminate**
  - **no infinite loop**
  - **no null pointer dereference**
  - **no access to arbitrary memory**
  - etc.

## The verifier at work {.xcode}

A program that reads the packet **without checking its bounds first** is rejected:

```text
libbpf: prog 'drop_icmp': BPF program load failed: Permission denied
libbpf: prog 'drop_icmp': -- BEGIN PROG LOAD LOG --
0: R1=ctx() R10=fp0
; void *data = (void *)(long)xdp->data; @ simple_filter.bpf.c:12
0: (61) r2 = *(u32 *)(r1 +0)          ; R1=ctx() R2_w=pkt(r=0)
; if (eth->h_proto != bpf_htons(ETH_P_IP)) @ simple_filter.bpf.c:19
1: (71) r3 = *(u8 *)(r2 +13)
invalid access to packet, off=13 size=1, R2(id=0,off=13,r=0)
R2 offset is outside of the packet
processed 2 insns (limit 1000000) max_states_per_insn 0 total_states 0 peak_states 0 mark_read 0
-- END PROG LOAD LOG --
libbpf: prog 'drop_icmp': failed to load: -13
libbpf: failed to load object 'simple_filter.bpf.o'
Error: failed to load object file
```

- `R2(…, r=0)`: the verifier knows the **readable range** of the packet pointer is 0 bytes — no `data_end` check proved more
- `-13` is `-EACCES`: the program was **rejected**, not a permission problem of the user
- Fix: compare `eth + 1` with `data_end` before reading `eth->h_proto`

## eBPF maps {.dense}

- Data structures used by **eBPF programs** and **user-space programs**
- Different map types depending on the use case:
  - **generic**: `ARRAY`, `HASH`, `QUEUE`…
  - **nested**: `ARRAY_OF_MAPS`, `HASH_OF_MAPS`
  - **large data volumes**: `PERF_EVENT_ARRAY`, `RINGBUF`…
  - **packet redirection**: `DEVMAP`, `CPUMAP`, `SOCKMAP`…
  - **local storage**: `CGROUP_STORAGE`, `TASK_STORAGE`, `SK_STORAGE`…
  - and many more — see `bpf_map_type` for the full list: <https://elixir.bootlin.com/linux/latest/ident/bpf_map_type>

```c
struct {
        __uint(type, BPF_MAP_TYPE_ARRAY);
        __type(key, int);
        __type(value, int);
        __uint(max_entries, 16);
} drop_count SEC(".maps");
```

## eBPF helpers

A set of **stable kernel functions** usable from eBPF programs:

| Helper | Purpose |
|---|---|
| `bpf_trace_printk` | Write a message to the trace buffer |
| `bpf_map_{lookup,update,delete}_elem` | Manipulate maps |
| `bpf_get_current_pid_tgid` | Get the current process ID and thread group ID |
| `bpf_get_current_uid_gid` | Get the current user ID and group ID |
| `bpf_get_current_comm` | Get the executable name of the current task |
| `bpf_get_current_task` | Get the current `task_struct` |

Many more are available: see `man 7 bpf-helpers` — <https://man7.org/linux/man-pages/man7/bpf-helpers.7.html>. Newer kernels also expose **kfuncs**: kernel functions callable from eBPF, without the stability guarantee of helpers.

## Writing eBPF programs: a simple example (1/2) {.code}

```c
#include <linux/bpf.h>
#include <linux/if_ether.h>
#include <linux/ip.h>
#include <linux/in.h>
#include <bpf/bpf_endian.h>
#include <bpf/bpf_helpers.h>

struct {
        __uint(type, BPF_MAP_TYPE_ARRAY);
        __type(key, int);
        __type(value, int);
        __uint(max_entries, 1);
} drop_count SEC(".maps");

SEC("xdp")
int drop_icmp(struct xdp_md *xdp)
{
        void *data_end = (void *)(long)xdp->data_end;
        void *data = (void *)(long)xdp->data;
        struct ethhdr *eth = data;
        struct iphdr *ip;
        int *count;
        int key = 0;

        if (eth + 1 > data_end)
                return XDP_DROP;
        [...]
```

## Writing eBPF programs: a simple example (2/2) {.code}

```c
        [...]
        if (eth->h_proto != bpf_htons(ETH_P_IP))
                return XDP_PASS;

        ip = data + sizeof(struct ethhdr);
        if (ip + 1 > data_end)
                return XDP_DROP;

        if (ip->protocol != IPPROTO_ICMP)
                return XDP_PASS;

        char fmt[] = "Dropping ICMP packet !";
        bpf_trace_printk(fmt, sizeof(fmt));

        count = bpf_map_lookup_elem(&drop_count, &key);
        if (count)
                *count += 1;   /* use __sync_fetch_and_add() if several CPUs update it */

        return XDP_DROP;
}

char __license[] SEC("license") = "GPL";
```

## An overview of hook points {.dense}

::: columns
::: {.column width="55%"}
![](images/a-hook-overview.jpg)
:::
::: column
eBPF programs are **event-driven**: they run when the kernel or an application passes a given **hook**. Predefined hooks include system calls, function entry/exit, kernel tracepoints, network events and more.
:::
:::

## Kprobes and uprobes as hook points {.dense}

::: columns
::: {.column width="55%"}
![](images/a-kprobe-uprobe-hooks.jpg)
:::
::: column
If no predefined hook exists for a given need, a **kprobe** or **uprobe** can attach eBPF programs almost anywhere in the kernel or in user applications.
:::
:::

## How are eBPF programs written?

- In many scenarios eBPF is used **indirectly**, through projects such as **Cilium**, **bcc** or **bpftrace**, which provide an abstraction on top of eBPF and do not require writing programs directly
- Users state their **intent** in a higher-level language, and these projects implement it by managing the eBPF programs
- When no abstraction exists for a use case, programs must be **written directly**. The Linux kernel expects eBPF programs to be loaded as **bytecode**
- Writing bytecode by hand is possible, but the most common practice is to use a compiler toolchain such as **LLVM** to turn **pseudo-C** code into eBPF bytecode

![](images/a-clang-target-bpf.jpg)

## Compilers: Clang and GCC

We need a compiler that can translate C programs into eBPF instructions. Today both **LLVM (clang)** and **GCC** can:

```sh
clang --target=bpf -O2 -g -c my_program.bpf.c -o my_program.bpf.o
# or
bpf-unknown-none-gcc -O2 -g -c my_program.bpf.c -o my_program.bpf.o
```

- `-O2` is required in practice: unoptimized eBPF code is usually rejected by the verifier
- `-g` produces **BTF** debug information (needed for CO-RE and for readable verifier logs)
- On Debian/Ubuntu, the GCC eBPF cross-compiler comes with the `gcc-bpf` package

## Loader and verification architecture {.dense}

::: columns
::: {.column width="55%"}
![](images/a-loader-architecture.jpg)
:::
::: column
Once the desired hook is identified, the eBPF program can be loaded into the kernel with the **`bpf()` system call** — usually through one of the existing eBPF libraries. When it is loaded, the program goes through **two steps** before being attached to the requested hook: **verification** and **JIT compilation**.
:::
:::

## Loading eBPF programs

Several ways to load a program:

- **Write our own loader** using the `bpf()` system call — see `man 2 bpf`
- Use **bpftool** and/or **iproute2**
- **Write our own loader** with higher-level languages and libraries (libbpf, cilium/ebpf, Aya…)

## Loading eBPF programs: the `bpf()` system call

```c
int bpf(int cmd, union bpf_attr *attr, unsigned int size);
```

A **single system call** for every eBPF operation, split into sub-commands:

::: columns
::: column
- `BPF_PROG_LOAD`
- `BPF_MAP_CREATE`
- `BPF_MAP_LOOKUP_ELEM`
- `BPF_MAP_UPDATE_ELEM`
:::
::: column
- `BPF_MAP_DELETE_ELEM`
- `BPF_BTF_LOAD`
- `BPF_LINK_CREATE`
- `BPF_PROG_TEST_RUN`
- …
:::
:::

Most sub-commands act on **file descriptors** (referring to a program, a map, BTF data…).

## Loading eBPF programs: bpftool {.code}

- **The** essential tool to develop, manage and debug eBPF
- Developed in the **kernel source tree** (see `tools/bpf/bpftool/`)
- A single command-line tool to manipulate **programs, maps, links, BTF data**, etc.

```text
$ bpftool help
Usage: bpftool [OPTIONS] OBJECT { COMMAND | help }
       bpftool batch file FILE
       bpftool version

       OBJECT := { prog | map | link | cgroup | perf | net | feature | btf | gen | struct_ops | iter }
       OPTIONS := { {-j|--json} [{-p|--pretty}] | {-d|--debug} |
                    {-V|--version} }
```

## bpftool: programs {.code}

List the loaded programs:

```text
$ bpftool prog
348: tracepoint  name sched_tracer  tag 3051de4551f07909  gpl
        loaded_at 2024-08-06T15:43:11+0200  uid 0
        xlated 376B  jited 215B  memlock 4096B  map_ids 146,148
        btf_id 545
```

Load (and optionally attach) a program:

```sh
mkdir /sys/fs/bpf/myprog
bpftool prog loadall trace_execve.bpf.o /sys/fs/bpf/myprog autoattach
```

Unload a program (remove its pins; it is freed when nothing else references it):

```sh
rm -rf /sys/fs/bpf/myprog
```

## bpftool: dump and trace log {.xcode}

Dump a loaded program (instructions after verification, with the source lines):

```text
$ bpftool prog dump xlated id 348
int sched_tracer(struct sched_switch_args * ctx):
; int sched_tracer(struct sched_switch_args *ctx)
   0: (bf) r4 = r1
   1: (b7) r1 = 0
; __u32 key = 0;
   2: (63) *(u32 *)(r10 -4) = r1
; char fmt[] = "Old task was %s, new task is %s\n";
   3: (73) *(u8 *)(r10 -8) = r1
   4: (18) r1 = 0xa7325207369206b
   6: (7b) *(u64 *)(r10 -16) = r1
   7: (18) r1 = 0x7361742077656e20
[...]
```

Show the messages written by eBPF programs (`bpf_trace_printk`):

```text
$ bpftool prog tracelog
kworker/u80:0-11  [013] d..41  1796.003605: bpf_trace_printk: Old task was kworker/u80:0, new task is swapper/13
<idle>-0          [013] d..41  1796.003609: bpf_trace_printk: Old task was swapper/13, new task is kworker/u80:0
sudo-18640        [010] d..41  1796.003613: bpf_trace_printk: Old task was sudo, new task is swapper/10
<idle>-0          [010] d..41  1796.003617: bpf_trace_printk: Old task was swapper/10, new task is sudo
[...]
```

## bpftool: maps {.code}

List the maps:

```text
$ bpftool map
80: array  name counter_map  flags 0x0
        key 4B  value 8B  max_entries 1  memlock 256B
        btf_id 421
82: array  name .rodata.str1.1  flags 0x80
        key 4B  value 33B  max_entries 1  memlock 288B
        frozen
96: array  name libbpf_global  flags 0x0
        key 4B  value 32B  max_entries 1  memlock 280B
[...]
```

Dump the content of a map:

```text
$ sudo bpftool map dump id 80
[{
        "key": 0,
        "value": 4877514
    }
]
```

## Interacting with attached programs

- We need to interact with the attached programs:
  - **retrieve the logs**
  - **read** the maps
  - **update** the maps
- Using bpftool for everything is impractical: we would rather write **our own programs**, dedicated to our eBPF-based feature
- Unlike eBPF programs themselves, these user-space programs can be written in many languages and frameworks:
  - **C**: libbpf
  - **Go**: ebpf-go (cilium/ebpf), libbpfgo
  - **Rust**: libbpf-rs, Aya (redbpf is unmaintained)
- The eBPF program itself can also be written in **Rust** (Aya)

## libbpf

A friendly **C library** that eases the development of eBPF tools:

- eBPF program **loader**
- **High-level and low-level APIs** for user space
- **Wrapper APIs** to call BPF helper functions from eBPF programs
- **CO-RE** (*Compile Once – Run Everywhere*), relying on BTF
- Support for **bpftool skeletons**

The sources live in the kernel source tree (`tools/lib/bpf`) and are mirrored at <https://github.com/libbpf/libbpf>: <https://elixir.bootlin.com/linux/latest/source/tools/lib/bpf/>

## libbpf and bpftool: the skeleton workflow {.code}

![](images/a-libbpf-skeleton-workflow.jpg){style="max-height:70mm"}

```sh
bpftool gen skeleton simple_filter.bpf.o name simple_filter > simple_filter.bpf.skel.h
gcc simple_filter.c -o simple_filter -lbpf
```

The **skeleton** header embeds the eBPF object and generates typed accessors (`skel->progs.drop_icmp`, `skel->maps.drop_count`).

## Writing our user-space program (1/2) {.code}

```c
#include <bpf/libbpf.h>
#include <unistd.h>
#include <signal.h>
#include <net/if.h>
#include "simple_filter.bpf.skel.h"

static bool quit = false;

void sigint(int unused)
{
        quit = true;
}

int main(int argc, char *argv[])
{
        int ifindex, key=0, count, ret, prog_fd;
        struct simple_filter *skel;

        signal(SIGINT, sigint);

        [...]
```

## Writing our user-space program (2/2) {.code}

```c
        [...]

        skel = simple_filter__open_and_load();
        if (!skel)
                exit(EXIT_FAILURE);

        prog_fd = bpf_program__fd(skel->progs.drop_icmp);
        ifindex = if_nametoindex("lo");
        ret = bpf_xdp_attach(ifindex, prog_fd, 0, NULL);

        while(!quit){
                ret = bpf_map__lookup_elem(skel->maps.drop_count, &key, sizeof(int),
                                           &count, sizeof(int), 0);
                if (!ret)
                        fprintf(stdout, "%d packets dropped\n", count);
                sleep(2);
        }
        bpf_xdp_detach(ifindex, 0, NULL);
        simple_filter__destroy(skel);

        return 0;
}
```

The elided parts include `<stdio.h>`, `<stdlib.h>` and `<stdbool.h>`, and error handling of `bpf_xdp_attach()`.

## Verification {.dense}

::: columns
::: {.column width="50%"}
![](images/a-verification.jpg)
:::
::: column
The verification step ensures the eBPF program is **safe to run**. It checks that the program meets several conditions, for example:
:::
:::

## Verification: the conditions

- The process loading the eBPF program holds the **required privileges**. Unless a dedicated setting is enabled, only privileged processes can load eBPF programs
- The program does **not crash** or harm the system
- The program **always runs to completion** — it does not sit in a loop forever, which would stop the system from making progress

## JIT compilation

- The **Just-In-Time (JIT)** compilation step translates the program's **generic bytecode** into **machine-specific instructions**, to optimize execution speed
- This makes eBPF programs run **as efficiently as natively compiled kernel code** or as code loaded as a kernel module
- JIT compilers exist for x86_64, arm64, riscv64, s390x, ppc64, LoongArch and more; `net.core.bpf_jit_enable` controls it (always on with `CONFIG_BPF_JIT_ALWAYS_ON`)

## Maps {.dense}

::: columns
::: {.column width="50%"}
![](images/a-maps.jpg)
:::
::: column
- A vital aspect of eBPF programs is the ability to **share collected information** and to **store state**
- For this, eBPF programs use **eBPF maps** to store and retrieve data in a wide set of data structures
- eBPF maps can be accessed **from eBPF programs** and **from user-space applications** via a system call
:::
:::

## Map types

A non-exhaustive list of supported map types, to give an idea of the diversity of data structures. For several types, both a **shared** variant and a **per-CPU** variant exist:

- **Hash tables, arrays**
- **LRU** (*Least Recently Used*)
- **Ring buffer**
- **Stack trace**
- **LPM** (*Longest Prefix Match*) — for routing-table lookups
- …

## Helper calls {.dense}

::: columns
::: {.column width="50%"}
![](images/a-helper-calls.jpg)
:::
::: column
- eBPF programs **cannot call arbitrary kernel functions**. If they could, they would be bound to a particular kernel version, which would make programs hard to port
- Instead, the kernel offers eBPF programs a set of **helper functions** that perform specific tasks and form a **well-known, stable API**
:::
:::

## What helpers do

The set of available helpers keeps evolving. Examples of tasks they perform:

- Generate **random numbers**
- Get the current **time and date**
- Access **eBPF maps**
- Get the **process or cgroup context**
- **Manipulate network packets** and forwarding logic

## Tail calls and function calls {.dense}

::: columns
::: {.column width="50%"}
![](images/a-tail-calls.jpg)
:::
::: column
- eBPF programs are **composable**, with **tail calls** and **function calls**
- **Function calls** (BPF-to-BPF calls) define and call functions inside an eBPF program
- **Tail calls** call and run **another eBPF program**, replacing the execution context — similar to how the `execve()` system call works for regular processes (there is no return to the caller)
:::
:::

## eBPF security: required privileges {.dense}

- *With great power comes great responsibility.* eBPF is an incredibly powerful technology that now runs at the heart of many critical pieces of software infrastructure
- During the development of eBPF and its inclusion in the Linux kernel, **security** was the most crucial aspect. It is ensured by **several layers**:
- **Required privileges**:
  - unless unprivileged eBPF is enabled, every process that loads eBPF programs into the kernel must run **privileged** (root) or hold the **`CAP_BPF`** capability (plus `CAP_PERFMON` or `CAP_NET_ADMIN` depending on the program type). Untrusted programs therefore cannot load eBPF programs
  - if unprivileged eBPF is enabled, unprivileged processes can load **some** eBPF programs (socket filters), with a reduced feature set and limited kernel access

::: tip
Check the setting with `sysctl kernel.unprivileged_bpf_disabled`: `1` or `2` means unprivileged eBPF is disabled — the default on most distributions and in mainline since Linux 5.16 (`CONFIG_BPF_UNPRIV_DEFAULT_OFF`).
:::

## eBPF security: the verifier {.dense}

Even when a process has the required privileges, **every program goes through the eBPF verifier**, which ensures the safety of the program. Examples of the constraints it enforces:

- Programs are validated to ensure they **always run to completion**: an eBPF program can never block or loop forever
- eBPF programs may contain **bounded loops**, but the program is only accepted if the verifier can prove the loop **always exits**
- Programs **cannot use uninitialized variables** or access memory **out of bounds**
- Programs must fit the system's **size limits**: arbitrarily large eBPF programs cannot be loaded
- The program must have a **finite complexity**: the verifier evaluates all possible execution paths and must finish the analysis within its complexity limit

::: tip
The verifier is a **safety** tool, checking that programs are safe to run. It is **not a security tool** that inspects *what* programs do: a privileged eBPF program can still read sensitive data or hide activity.
:::

## eBPF security: hardening {.dense}

After successful verification, the eBPF program goes through a **hardening** step, stronger or lighter depending on whether it is loaded by a privileged or unprivileged process:

- **Program execution protection**: the kernel memory holding an eBPF program is protected and made **read-only**. If anything — a kernel bug or a malicious manipulation — tries to modify the program, the kernel **crashes** instead of running the corrupted program
- **Mitigation against Spectre**: under speculation, CPUs may mispredict branches and leave observable side effects that can be extracted through a side channel. For example, eBPF programs **mask memory accesses** so that accesses under transient instructions are redirected to controlled areas; the verifier also follows program paths reachable only under speculative execution; and the JIT compiler emits **retpolines** when tail calls cannot be converted to direct calls
- **Constant blinding**: all constants in the code are blinded to prevent **JIT spraying** attacks — attackers injecting executable code as constants which, combined with another kernel bug, would let them jump into the eBPF program's memory and run code

## eBPF security: execution context abstraction

- eBPF programs **cannot access arbitrary kernel memory directly**
- Data and data structures **outside the program's context** are reachable **only through eBPF helpers** (and kfuncs)
- This guarantees consistent data access and limits it to the **privileges of the eBPF program**
- For example, a running eBPF program may modify data in **some** data structures, if the modification can be **guaranteed safe**
- An eBPF program **cannot modify kernel data structures at random**

# VI. Why eBPF?

## The power of programmability

- Twenty years ago, web pages were almost exclusively written in a static markup language (**HTML**): a web page was essentially a document that an application (the browser) could display
- Today, web pages have become full-fledged **applications**, and web technology has replaced the vast majority of applications written in compiled languages
- **What made this evolution possible?**

::: tip
The short answer: **programmability**, with the introduction of **JavaScript**.
:::

## What JavaScript did for the browser {.dense}

- JavaScript unlocked a massive revolution that turned browsers into something close to independent operating systems
- Programmers were **no longer bound to the browser version** their users ran. Instead of convincing standards bodies that a new HTML tag was needed, they had the building blocks for their project — which **decoupled the pace of innovation** of the browser from that of the applications running on it
- (A simplification: HTML evolved too and contributed, but HTML alone would not have been enough)

The keys to JavaScript's success — each one has an **eBPF equivalent**, for the same reasons:

| Key | JavaScript in the browser | eBPF in the kernel |
|---|---|---|
| **Safety** | Untrusted code runs in the user's browser → programs are **sandboxed** and cut off from browser data | Programs are checked by the **verifier** and run in a constrained environment |
| **Continuous delivery** | Program logic evolves **without shipping new browser versions**: the browser provides the building blocks | Kernel behavior changes **without new kernel versions**: the kernel provides hooks, helpers and maps |
| **Performance** | A **JIT compiler** keeps execution fast | A **JIT compiler** turns bytecode into native machine code |

## eBPF's impact on the Linux kernel {.image}

To understand the impact of eBPF programmability on Linux, we need a high-level view of the kernel architecture and of how it interacts with applications and hardware:

![](images/b-linux-kernel-architecture.jpg){style="max-height:62mm"}

::: credit
Figure: ebpf.io (CC BY 4.0)
:::

## Changing kernel behavior: the two historical options

- The main purpose of the Linux kernel is to **abstract the hardware** (real or virtual) and to provide a consistent API (**system calls**) that lets applications run and share resources
- A large set of subsystems and abstractions shares this work; each subsystem usually offers some level of **configuration** for different user needs
- When the desired behavior **cannot be configured**, the kernel itself must change. Historically, that left two options:

::: columns
::: column
### Native support

1. Change the kernel source code and convince the Linux kernel community that the change is needed
2. Wait **several years** for the new kernel version to reach users' distributions
:::
::: column
### Kernel module

1. Write a kernel module
2. Fix it regularly, since **every kernel release can break it**
3. Risk of **corrupting the kernel**, since modules run without safety constraints
:::
:::

## eBPF: a third option

- eBPF offers a new option that makes it possible to **reprogram the behavior of the Linux kernel** without changing the kernel source code and without loading a kernel module
- In many ways, this is very similar to how JavaScript and other scripting languages unlocked the evolution of systems that had become hard or expensive to change

::: tip
The program is loaded at runtime, verified for safety, JIT-compiled, and attached to a hook — and it can be replaced or removed at any time, without a reboot.
:::

## Development toolchains: BCC {.image}

**BCC** lets users write **Python programs with embedded eBPF programs**. It mainly targets application and system **profiling and tracing**: the eBPF program collects statistics or generates events, and a user-space collector reads the data and displays it in a human-readable form. Running the Python program generates the eBPF bytecode and loads it into the kernel.

![](images/b-toolchain-bcc.jpg){style="max-height:50mm"}

::: credit
Figure: ebpf.io (CC BY 4.0)
:::

## Development toolchains: bpftrace {.image}

**bpftrace** is a high-level tracing language for eBPF on Linux. It uses **LLVM** as a back end to compile scripts into eBPF bytecode (historically it relied on BCC to load programs; recent versions use libbpf). It builds on the existing Linux tracing capabilities: dynamic kernel tracing (**kprobes**), dynamic user-level tracing (**uprobes**) and **tracepoints**. The language is inspired by awk and C, and by predecessor tracers such as DTrace and SystemTap.

![](images/b-toolchain-bpftrace.jpg){style="max-height:50mm"}

::: credit
Figure: ebpf.io (CC BY 4.0)
:::

## Development toolchains: eBPF Go library {.image}

The **eBPF Go library** (`github.com/cilium/ebpf`) is a generic eBPF library that decouples **getting the eBPF bytecode** from **loading and managing** eBPF programs. eBPF programs are usually written in a higher-level language and compiled to eBPF bytecode with clang/LLVM.

![](images/b-toolchain-ebpf-go.jpg){style="max-height:48mm"}

::: credit
Figure: ebpf.io (CC BY 4.0)
:::

## Development toolchains: libbpf (C/C++) {.image}

**libbpf** is a generic C/C++ eBPF library that manages the programs contained in eBPF object files generated by clang/LLVM. It **decouples loading** programs into the kernel from **attaching** them, abstracts the `bpf()` system call, and offers easy-to-use APIs to applications.

![](images/b-toolchain-libbpf.jpg){style="max-height:48mm"}

::: credit
Figure: ebpf.io (CC BY 4.0)
:::

# VII. Life of a Packet in eBPF

## BPF: a virtual machine inside the kernel {.dense}

- BPF is a very flexible and efficient **virtual-machine-like construct** in the Linux kernel that runs bytecode safely at various hook points
- It is used in many Linux kernel subsystems, most prominently **networking**, **tracing** and **security** (e.g. sandboxing)
- BPF has existed since 1992, but this section deals with **extended BPF (eBPF)**, which first appeared in Linux **3.18** and made the original version — now called **classic BPF (cBPF)** — obsolete
- cBPF is best known as the packet filtering language used by **tcpdump**. Today the kernel runs **only eBPF**: loaded cBPF bytecode is transparently translated into eBPF before it runs
- This section uses the term **BPF** unless the difference between eBPF and cBPF matters
- Although the name *Berkeley Packet Filter* suggests packet filtering, the instruction set is now generic and flexible enough for many uses beyond networking

## Life cycle of a BPF program and its objects {.image}

![](images/b-ebpf-program-lifecycle-objects.jpg){style="max-height:68mm"}

`bpf()` → user-space loader → **verifier** (reject ✗ or accept ✓) → **JIT** → attach to kernel hooks (kprobes, uprobes, tracepoints, …). Maps and links are kernel objects with a reference count: they live while a file descriptor, a **pin** in BPFFS, or an attachment holds them.

## Networking hook points used by Cilium (1/2) {.xdense}

The Linux kernel provides a set of BPF hooks in the network stack. The **Cilium** datapath uses them to load BPF programs that, combined, build higher-level networking constructs.

- **XDP**: the XDP hook sits at the **earliest point** of the network driver and runs the BPF program as soon as a packet is received. The program runs directly on the packet data before any other processing, which gives the best performance. It is ideal for **filtering** programs that drop malicious or unexpected traffic, and for common **DDoS** protection mechanisms
- **Traffic control ingress/egress (tc)**: BPF programs attached to the tc hook are attached to a network interface, like XDP, but run **after** the network stack has done its initial processing of the packet. The hook runs before the L3 layers of the stack but has access to most of the packet metadata. Ideal for **local node processing**: enforcing L3/L4 endpoint policy and redirecting traffic to endpoints. On network-facing devices, tc can be combined with XDP; the traffic reaching tc can then reasonably be assumed to be legitimate and destined for the host
- **Containers** usually use a virtual device called a **veth pair**, a virtual link between the container and the host. By attaching to the tc ingress hook on the host side of the veth pair, Cilium can monitor and enforce policy on **all traffic leaving a container**. By attaching a BPF program to the veth pair of each container, and routing all network traffic to the host-side virtual devices through another BPF program attached to the tc ingress hook, Cilium can monitor and enforce policy on **all traffic entering or leaving the node**

::: credit
Source: Cilium documentation, "eBPF Datapath — Introduction"
:::

## Networking hook points used by Cilium (2/2)

- **Socket operations**: the socket operations hook is attached to a specific **cgroup** and runs on **TCP events**. Cilium attaches a BPF sock_ops program to the root cgroup and uses it to monitor TCP state transitions, in particular to the **ESTABLISHED** state. When a socket becomes ESTABLISHED and has a node-local peer (possibly a local proxy), a socket send/recv program is attached
- **Socket send/recv**: this hook runs on **every send operation** performed by a TCP socket. The program can inspect the message and either **drop** it, **send** it to the TCP layer, or **redirect** it to another socket. Cilium uses it to accelerate data path redirections, as described next

::: credit
Source: Cilium documentation, "eBPF Datapath — Introduction"
:::

## Cilium networking objects (1/2) {.xdense}

Combining the hooks above with virtual interfaces (`cilium_host`, `cilium_net`), an optional overlay interface (`cilium_vxlan`), Linux kernel crypto support and a user-space proxy (**Envoy**), Cilium builds the following networking objects:

- **Prefilter**: runs an **XDP** program and provides a set of prefilter rules for best-performance filtering. A set of CIDR maps supplied by the Cilium agent is used for lookups; the packet is either **dropped** (e.g. the destination is not a valid endpoint) or **allowed** to be processed by the stack. It is easy to extend with new prefilter criteria
- **Endpoint policy**: implements Cilium **endpoint enforcement**. It uses a map to look up the **identity** and **policy** of a packet, and scales well to large numbers of endpoints. Depending on the policy, it may drop the packet, forward it to a local endpoint, to the service object, or to the L7 policy object for further L7 rules. This is the **primary object** of the Cilium datapath: it maps packets to identities and enforces L3 and L4 policy
- **Service**: performs a map lookup on the destination IP and, optionally, the destination port of every received packet. If a matching entry is found, the packet is forwarded to one of the configured L3/L4 endpoints. The service block can implement a **standalone load balancer** on any interface through the tc ingress hook, or be integrated into the endpoint policy object

::: credit
Source: Cilium documentation, "eBPF Datapath — Introduction"
:::

## Cilium networking objects (2/2) {.xdense}

- **L3 encryption**:
  - *Ingress*: marks packets for decryption, hands them to the Linux **xfrm** (transform) layer, and once decrypted receives them back and passes them up the stack. Depending on the mode (direct routing or overlay), this is a BPF **tail call** or the Linux routing stack that passes the packet to the next object. The key is encoded in the IPsec header, so **no key lookup** is needed on ingress
  - *Egress*: a map lookup on the destination IP decides whether the packet must be encrypted and which keys are available on the destination node. The most recent key available on both nodes is chosen and the packet is marked for encryption, then handed to the xfrm layer. The encrypted packet then goes to the next layer: either the Linux stack for routing, or a direct tail call when an overlay is used
- **Socket layer enforcement**: uses two hooks (socket operations and socket send/recv) to monitor and attach to all TCP sockets of Cilium-managed endpoints, including any L7 proxy. The operations hook identifies the sockets that are candidates for acceleration: all **node-local connections** (endpoint to endpoint) and any connection to a Cilium proxy. These sockets then have all their messages handled by the send/recv hook, which uses a **fast redirect** — after checking that every policy implemented in Cilium is valid for the socket/endpoint mapping — to send the message **directly to the peer socket**
- **L7 policy**: redirects proxy traffic to a Cilium **user-space proxy instance**. Cilium uses **Envoy**, which then forwards the traffic or generates the appropriate reject messages according to the configured L7 policy

The next slides show how these objects combine: endpoint to endpoint, egress from an endpoint, and ingress to an endpoint.

::: credit
Source: Cilium documentation, "eBPF Datapath — Introduction"
:::

## Endpoint to endpoint {.image}

![](images/b-cilium-endpoint-to-endpoint.jpg)

- The local endpoint-to-endpoint flow, with optional **L7 policy** on egress and ingress
- With socket layer enforcement enabled for TCP, the handshake that sets up the connection traverses the endpoint policy object **until the TCP state is ESTABLISHED**; after that, only the L7 policy object is still required

::: credit
Figure: Cilium documentation (Cilium 1.13 datapath)
:::

## Egress from an endpoint {.image}

![](images/b-cilium-egress-from-endpoint.jpg){style="max-height:58mm"}

Local endpoint to the outside world, with an optional **overlay network**: traffic is forwarded through the Linux network interface of the overlay, `cilium_vxlan` by default. With socket layer enforcement and an L7 proxy, the endpoint policy block between the endpoint and the L7 policy is skipped for TCP traffic. An optional **L3 encryption** block encrypts the packet when enabled.

::: credit
Figure: Cilium documentation (Cilium 1.13 datapath)
:::

## Ingress to an endpoint {.image}

![](images/b-cilium-ingress-to-endpoint.jpg){style="max-height:60mm"}

Ingress to a local endpoint, with an optional overlay network. Socket layer enforcement avoids a set of policy traversals between the proxy and the endpoint socket. If the packet is encrypted on arrival, it is **decrypted first**, then handled by the normal flow.

::: credit
Figure: Cilium documentation (Cilium 1.13 datapath)
:::

# VIII. eBPF Maps

## Map capacity limits {.dense}

- All BPF maps are created with an **upper capacity limit**. Any insertion beyond the limit **fails**, which limits the scalability of the datapath
- Cilium's defaults can be raised in the source code, and several of them with `cilium-agent` options: `--bpf-auth-map-max`, `--bpf-ct-global-tcp-max`, `--bpf-ct-global-any-max`, `--bpf-nat-global-max`, `--bpf-neigh-global-max`, `--bpf-policy-map-max`, `--bpf-fragments-map-max`, `--bpf-lb-map-max`
- When `--bpf-ct-global-tcp-max` and/or `--bpf-ct-global-any-max` are set, the NAT table (`--bpf-nat-global-max`) must not exceed **2/3 of the combined CT tables** (TCP + UDP). This is set automatically if `--bpf-nat-global-max` is not given explicitly, or when dynamic map sizing is used
- `--bpf-map-dynamic-size-ratio` sizes several large maps at agent start-up as a **ratio of total system memory**: e.g. `0.0025` = 0.25 % of total memory. It applies to the maps that use the most memory: `cilium_ct_{4,6}_global`, `cilium_ct_{4,6}_any`, `cilium_nodeport_neigh{4,6}`, `cilium_snat_v{4,6}_external` and `cilium_lb{4,6}_reverse_sk`
- For comparison, **kube-proxy** sizes the Linux connection tracking table from the number of CPU cores: **32768 entries per core**, with a minimum of **131072** entries

::: credit
Source: Cilium documentation, "BPF Map Limitations"
:::

## Cilium BPF maps: default limits {.dense .tight}

::: columns
::: column
| Map | Scope | Default limit |
|---|---|---|
| Auth | node | 512k |
| Connection tracking | node or endpoint | 1M TCP / 256k UDP |
| NAT | node | 512k |
| Neighbor table | node | 512k |
| Endpoints | node | 64k |
| IP cache | node | 512k |
| Service load balancer | node | 64k |
| Service backends | node | 64k |
| Policy | endpoint | 16k |
:::
::: column
| Map | Scope | Default limit |
|---|---|---|
| Proxy map | node | 512k |
| Tunnel | node | 64k |
| IPv4 fragmentation | node | 8k |
| Session affinity | node | 64k |
| IPv4 masquerading | node | 16k |
| IPv6 masquerading | node | 16k |
| Service source ranges | node | 64k |
| Egress policy | endpoint | 16k |
| Node | node | 16k |
:::
:::

The scale implications of each limit (e.g. "max 1M concurrent TCP connections") are listed in the Cilium documentation, "BPF Map Limitations".

## Connection tracking: Cilium vs. kube-proxy {.dense .tight}

Cilium has its own connection tracking tables as BPF maps. Their size is computed from the **total memory** of the node, with a minimum of **131072** entries whatever the memory. The table compares the value kube-proxy sets with the value Cilium sets for its own tables when configured with `--bpf-map-dynamic-size-ratio: 0.0025`:

| vCPU | Memory (GiB) | kube-proxy CT entries | Cilium CT entries |
|---:|---:|---:|---:|
| 1 | 3.75 | 131072 | 131072 |
| 2 | 7.5 | 131072 | 131072 |
| 4 | 15 | 131072 | 131072 |
| 8 | 30 | 262144 | 284560 |
| 16 | 60 | 524288 | 569120 |
| 32 | 120 | 1048576 | 1138240 |
| 64 | 240 | 2097152 | 2276480 |
| 96 | 360 | 3145728 | 4552960 |

::: credit
Source: Cilium documentation, "BPF Map Limitations"
:::

# IX. Hands-on Labs

## Labs in this repository {.dense .tight}

The `labs/` directory of this repository contains **clean, self-contained examples**, written for this course:

| Lab | Topic |
|---|---|
| `labs/01-hello-xdp` | Minimal XDP program, loaded with `ip` or `bpftool` |
| `labs/02-execve-tracer` | Trace every `execve()` with a tracepoint |
| `labs/03-kprobe-tracefs` | Kprobe through tracefs, no eBPF code |
| `labs/04-uprobe-tracefs` | Uprobe on bash `readline()` through tracefs |
| `labs/05-bpftrace` | bpftrace one-liners and `.bt` scripts |
| `labs/06-bcc` | BCC (Python) examples |
| `labs/07-libbpf-ringbuf` | libbpf skeleton + ring buffer user-space loader |
| `labs/08-xdp-drop-icmp` | XDP program that drops ICMP packets |
| `labs/09-tc-ingress` | tc ingress program |

Build them all with `make -C labs`. Loading and attaching programs requires root (or `CAP_BPF` + `CAP_PERFMON`/`CAP_NET_ADMIN`).

The walkthrough examples in the rest of this section come from the upstream **bpf-developer-tutorial** by eunomia-bpf: <https://github.com/eunomia-bpf/bpf-developer-tutorial> (MIT license).

## Prerequisites to install {.code}

On Debian/Ubuntu:

```sh
sudo apt-get install \
    clang \
    llvm \
    libelf-dev \
    libpcap-dev \
    zlib1g-dev \
    libbpf-dev \
    build-essential \
    linux-headers-$(uname -r) \
    bpftool \
    libelf1
```

- On **Ubuntu**, `bpftool` is shipped in `linux-tools-common` / `linux-tools-$(uname -r)` rather than in a `bpftool` package
- `bpftrace` and `bpfcc-tools` (BCC) are separate packages, covered in their own sections

## eunomia-bpf: `ecli` to run eBPF programs {.code}

**ecli** runs eBPF programs packaged by eunomia-bpf (a JSON package or a URL).

Installation:

```sh
wget https://aka.pw/bpf-ecli -O ecli && chmod +x ./ecli && sudo cp ./ecli /usr/bin
# same binary from the release page:
# https://github.com/eunomia-bpf/eunomia-bpf/releases/latest/download/ecli
```

Usage:

```text
$ ecli
error: Either use subcommand, or directly provide program URL
Usage: ecli-rs [COMMAND_LINE]... [COMMAND]
For more information, try '--help'.
```

## eunomia-bpf: `ecc` to compile eBPF programs {.code}

**ecc** is a compiler toolchain that builds eBPF kernel code into an object file plus a configuration file (`package.json`).

Installation:

```sh
wget https://github.com/eunomia-bpf/eunomia-bpf/releases/latest/download/ecc \
  && chmod +x ./ecc && sudo cp ./ecc /usr/bin
```

Usage:

```text
$ ecc
error: the following required arguments were not provided:
  <SOURCE_PATH>
Usage: ecc <SOURCE_PATH> [EXPORT_EVENT_HEADER]
For more information, try '--help'.
```

## Check: `CONFIG_BPF_SYSCALL` {.code}

The kernel must be built with BPF support. Check the kernel configuration:

```sh
# Kernels that expose their configuration in /proc
zgrep CONFIG_BPF /proc/config.gz
zgrep CONFIG_BPF_SYSCALL /proc/config.gz

# Debian/Ubuntu
grep CONFIG_BPF /boot/config-$(uname -r)

# Fedora/CentOS/RHEL
grep CONFIG_BPF /boot/config-$(uname -r)
```

(`zgrep` also works on uncompressed files, so the original `zgrep … /boot/config-*` form works too.)

## Check: `CONFIG_BPF` options {.code}

```text
$ grep CONFIG_BPF /boot/config-$(uname -r)
CONFIG_BPF=y
CONFIG_BPF_SYSCALL=y
CONFIG_BPF_JIT=y
CONFIG_BPF_JIT_ALWAYS_ON=y
CONFIG_BPF_JIT_DEFAULT_ON=y
CONFIG_BPF_UNPRIV_DEFAULT_OFF=y
# CONFIG_BPF_PRELOAD is not set
CONFIG_BPF_LSM=y
CONFIG_BPF_STREAM_PARSER=y
CONFIG_BPF_EVENTS=y
CONFIG_BPF_KPROBE_OVERRIDE=y
```

- `BPF_SYSCALL`: the `bpf()` system call · `BPF_JIT*`: JIT compiler, always on · `BPF_UNPRIV_DEFAULT_OFF`: unprivileged BPF disabled by default
- `BPF_LSM`: BPF LSM programs (lab 19) · `BPF_EVENTS`: kprobe/tracepoint programs · `BPF_KPROBE_OVERRIDE`: `bpf_override_return()`

## Check: `RLIMIT_MEMLOCK` {.code}

```sh
ulimit -l                         # current locked-memory limit (KiB)

sudo -s                           # ulimit is a shell builtin: "sudo ulimit" does not work
ulimit -l unlimited               # raise it for this root shell only
```

Permanent change, in `/etc/security/limits.conf`:

```text
*   soft   memlock   unlimited
*   hard   memlock   unlimited
# or a fixed value, in KiB:
*   soft   memlock   262144
*   hard   memlock   262144
```

::: tip
Since **Linux 5.11**, BPF memory is charged to the memory **cgroup** instead of `RLIMIT_MEMLOCK`, and libbpf ≥ 1.0 no longer needs the limit raised. This check matters on older kernels.
:::

## Check: bpftool and tracing {.code}

```sh
sudo bpftool prog list                          # bpftool works and can list programs
sudo ls /sys/fs/bpf/                            # the BPF filesystem (bpffs) is mounted
sudo cat /sys/kernel/debug/tracing/trace_pipe   # shows bpf_printk() messages
```

- On recent kernels, tracefs is also mounted at `/sys/kernel/tracing` (`/sys/kernel/debug/tracing` requires debugfs)
- `trace_pipe` is a consuming read: each message is shown once, to a single reader

## Memo: load and unload an XDP program {.code}

Two approaches: with `ip` (iproute2) or with `bpftool`.

```sh
# iproute2
sudo ip link set dev eth0 xdp obj hello.bpf.o sec xdp
#   eth0     -> the network interface to test XDP on
#   sec xdp  -> matches the SEC("xdp") section in the .c file

sudo ip link set dev eth0 xdp off               # detach/unload the program
```

```sh
# bpftool
sudo bpftool prog load hello.bpf.o /sys/fs/bpf/hello
sudo bpftool prog show pinned /sys/fs/bpf/hello  # gives the program <ID>
sudo bpftool net attach xdp id <ID> dev eth0
sudo bpftool net detach xdp dev eth0             # detach
sudo rm /sys/fs/bpf/hello                        # unpin -> program freed
```

## Memo: load a raw tracepoint program {.code}

Raw tracepoints are mostly used for tracing, e.g. on system calls. With bpftool, `autoattach` attaches the program according to its `SEC()` name (e.g. `SEC("raw_tracepoint/sys_enter")`) and pins the resulting **link**:

```sh
sudo bpftool prog load hello-func.bpf.o /sys/fs/bpf/hello-func autoattach
sudo bpftool link show                 # the attachment
sudo bpftool perf show                 # tracepoint/kprobe attachments, per process
```

- `bpftool prog attach` is for attaching to **maps** (sockmap, flow dissector…), not to tracepoints
- List the available tracepoints:

```sh
sudo ls /sys/kernel/tracing/events/raw_syscalls/   # sys_enter, sys_exit
sudo bpftrace -l 'tracepoint:syscalls:*' | head
sudo bpftool net list                              # XDP/tc attachments on interfaces
```

## Memo: read the BPF logs (`bpf_printk`) {.code}

Every `bpf_printk()` call writes to the **kernel trace pipe**:

```sh
sudo cat /sys/kernel/debug/tracing/trace_pipe
```

Sample output:

```text
Hello World 0
Hello World 1
...
Syscall: 59
Syscall: 2
```

- `bpf_printk()` is for **debugging** only: it is slow and the trace buffer is shared system-wide. Use **maps** or a **ring buffer** to send data to user space in real tools

## Memo: clean up / unload {.code}

```sh
# XDP
sudo ip link set dev eth0 xdp off

# Raw tracepoint loaded with "bpftool prog load ... autoattach"
sudo rm /sys/fs/bpf/hello-func        # removing the pinned link detaches the program
```

::: tip
For more complex programs you usually write a small **loader** in C or Python (libbpf or BCC) to load and attach the programs and read the BPF maps. For a quick test, `ip` and `bpftool` are enough.
:::

## Memo: check the running eBPF programs (1/2) {.code}

Pinned objects in the BPF filesystem:

```text
$ sudo ls -al /sys/fs/bpf/
total 0
drwx-----T  3 root root 0 nov. 17 13:41 .
drwxr-xr-x 10 root root 0 nov. 17 13:25 ..
-rw-------  1 root root 0 nov. 17 13:41 execve_tracer
drwx------  2 root root 0 nov. 17 15:00 snap
```

The directory reflects pins and unpins in real time.

## Memo: check the running eBPF programs (2/2) {.code}

```text
$ sudo ./bpftool prog list
(…)
67: cgroup_device  tag 03b4eaae2f14641a  gpl
        loaded_at 2025-11-17T13:26:30+0100  uid 1000
        xlated 296B  jited 167B  memlock 4096B  map_ids 10
180: tracepoint  name handle_tracepoint  tag b36af1abfd77d74e  gpl
        loaded_at 2025-11-17T20:17:22+0100  uid 0
        xlated 72B  jited 52B  memlock 4096B  map_ids 46
        btf_id 358
        pids hello_world.out(31609)
```

- `xlated`: size of the verified (translated) bytecode · `jited`: size of the native code
- `pids`: the processes that hold a file descriptor on the program — here, the loader that keeps it alive

## The upstream tutorial: list of examples {.xcode}

```text
$ git clone https://github.com/eunomia-bpf/bpf-developer-tutorial
$ cd bpf-developer-tutorial/src/
0-introduce            13-tcpconnlat   26-sudo                   39-nginx
1-helloworld           14-tcpstates    27-replace                40-mysql
2-kprobe-unlink        15-javagc       28-detach                 41-xdp-tcpdump
3-fentry-unlink        16-memleak      29-sockops                42-xdp-loadbalancer
4-opensnoop            17-biopattern   30-sslsniff               43-kfuncs
5-uprobe-bashreadline  18-further-reading  31-goroutine          44-scx-simple
6-sigsnoop             19-lsm-connect  32-wallclock-profiler     45-scx-nest
7-execsnoop            20-tc           33-funclatency            46-xdp-test
8-exitsnoop            21-xdp          34-syscall                47-cuda-events
9-runqlat              22-android      35-user-ringbuf           48-energy
10-hardirqs            23-http         36-userspace-ebpf         49-hid
11-bootstrap           24-hide         37-uprobe-rust
12-profile             25-signal       38-btf-uprobe
```

- Run `make` in this directory to build all the examples
- Read `SUMMARY.md` for details on each lab
- The original session kept a clone of this repository (and other tutorials) under `labs/`; this repository only **references** them (see `references/`)

## Tutorial contents: getting started {.dense}

This part contains simple eBPF programs and introductions. It mainly uses the **eunomia-bpf** framework to simplify development, and presents the basic principles and development workflow of eBPF.

| Lab | Topic |
|---|---|
| 0-introduce | Introduction to the core concepts and tools |
| 1-helloworld | Hello World: framework and development workflow |
| 2-kprobe-unlink | Monitoring `unlink` system calls with a kprobe |
| 3-fentry-unlink | Monitoring `unlink` system calls with fentry |
| 4-opensnoop | Capturing file opens, filtering with global variables |
| 5-uprobe-bashreadline | Capturing `readline` function calls with a uprobe |
| 6-sigsnoop | Capturing signals sent, storing state in hash maps |
| 7-execsnoop | Capturing process execution, sending events through a perf event array |
| 8-exitsnoop | Monitoring process exit events through a ring buffer |
| 9-runqlat | Capturing scheduler latency as a histogram |
| 10-hardirqs | Capturing interrupts with hardirqs or softirqs |

## Tutorial contents: advanced examples {.dense}

Complete eBPF projects, mainly based on **libbpf**, combined with real applications and practical use cases:

| Lab | Topic |
|---|---|
| 11-bootstrap | User-space development with libbpf, tracing `exec()` and `exit()` |
| 12-profile | Performance analysis with an eBPF profiler |
| 13-tcpconnlat | TCP connection latency statistics with libbpf |
| 14-tcpstates | Recording TCP connection states and TCP RTT |
| 15-javagc | Measuring Java GC duration in user space with USDT |
| 16-memleak | Monitoring memory leaks |
| 17-biopattern | Counting random vs. sequential disk I/O |
| 18-further-reading | Further reading: papers, projects |
| 19-lsm-connect | Security detection and defense with LSM |
| 20-tc | Traffic control (tc) |
| 21-xdp | Programmable packet processing with XDP |

## Tutorial contents: in-depth topics (1/2) {.dense}

Advanced eBPF topics: eBPF on Android, attacks and defenses that use eBPF, complex tracing. Combining the user-mode and kernel-mode sides of eBPF brings great power — **and security risks**.

::: columns
::: column
### GPU

- **47-cuda-events**: tracing CUDA operations on the GPU
- **xpu/npu-kernel-driver**: tracing Intel NPU kernel driver operations
- **xpu flamegraph**: building a GPU flame graph profiler with CUPTI
- **xpu/gpu-kernel-driver**: monitoring GPU driver activity with kernel tracepoints

### Scheduler

- **44-scx-simple**: introduction to the BPF scheduler (sched_ext)
- **45-scx-nest**: implementing the `scx_nest` scheduler
:::
::: column
### Networking

- **23-http**: L7 tracing with eBPF — HTTP and beyond, via socket filters and syscall tracepoints
- **29-sockops**: accelerating network request forwarding with sockops
- **41-xdp-tcpdump**: capturing TCP information with XDP
- **42-xdp-loadbalancer**: an XDP load balancer
- **46-xdp-test**: building a high-performance XDP packet generator
:::
:::

## Tutorial contents: in-depth topics (2/2) {.dense}

::: columns
::: column
### Tracing

- **30-sslsniff**: capturing SSL/TLS plaintext with uprobes
- **31-goroutine**: tracing goroutine states with eBPF
- **33-funclatency**: measuring function latency
- **37-uprobe-rust**: tracing Rust user-space applications with uprobes
- **39-nginx**: tracing Nginx requests
- **40-mysql**: tracing MySQL queries
- **48-energy**: per-process energy consumption monitoring
:::
::: column
### Security

- **24-hide**: hiding process or file information
- **25-signal**: killing malicious processes with `bpf_send_signal`
- **26-sudo**: privilege escalation by tampering with file contents
- **27-replace**: transparent text replacement in file reads
- **28-detach**: running eBPF after the application exits — the life cycle of eBPF programs
- **34-syscall**: modifying system call arguments with eBPF
:::
:::

::: warn
The security examples show how eBPF can be **abused** by an attacker with root privileges. Run them only in a disposable VM — and use them to design detection (e.g. monitoring `bpf()` calls and loaded programs).
:::

## 1-helloworld: source code {.code}

`cd 1-helloworld/` — a simple eBPF program that prints a message from the kernel. *Upstream: eunomia-bpf/bpf-developer-tutorial (MIT).*

```c
/* SPDX-License-Identifier: (LGPL-2.1 OR BSD-2-Clause) */
#define BPF_NO_GLOBAL_DATA
#include <linux/bpf.h>
#include <bpf/bpf_helpers.h>
#include <bpf/bpf_tracing.h>

typedef unsigned int u32;
typedef int pid_t;
const pid_t pid_filter = 0;

char LICENSE[] SEC("license") = "Dual BSD/GPL";

SEC("tp/syscalls/sys_enter_write")
int handle_tp(void *ctx)
{
	pid_t pid = bpf_get_current_pid_tgid() >> 32;
	if (pid_filter && pid != pid_filter)
		return 0;
	bpf_printk("BPF triggered sys_enter_write from PID %d.\n", pid);
	return 0;
}
```

## 1-helloworld: how it works {.dense}

- `SEC("tp/syscalls/sys_enter_write")` attaches the function to the **`sys_enter_write` tracepoint**, triggered every time **any process** calls `write()`
- It gets the current PID with `bpf_get_current_pid_tgid()` — the PID (thread group ID) is in the **upper 32 bits**
- It applies an optional PID filter: the constant `pid_filter` is 0 here, so **all processes** are traced; otherwise only the matching PID would be
- It writes a log line to the kernel trace buffer with `bpf_printk()`, readable from user space with `sudo cat /sys/kernel/debug/tracing/trace_pipe`
- It returns 0, as required for this type of handler

### eBPF-specific points

- `BPF_NO_GLOBAL_DATA` avoids global (static) data, which kernels before **5.2** do not support — maximum compatibility
- A program like this is the classic eBPF "hello world": it validates the toolchain and the integration, and is a good skeleton for more advanced processing

## 1-helloworld: line by line {.dense}

`#define BPF_NO_GLOBAL_DATA`
: disables eBPF global variables (`.data`/`.bss`/`.rodata` maps), for old kernels (before 5.2) or for maximum compatibility with the old eBPF ABI

`#include <linux/bpf.h>`, `<bpf/bpf_helpers.h>`, `<bpf/bpf_tracing.h>`
: eBPF type definitions, helper declarations and the macros needed (`SEC()`, `bpf_printk()`, …)

`typedef unsigned int u32; typedef int pid_t;`
: common C type definitions, since `vmlinux.h` is not included here

`const pid_t pid_filter = 0;`
: constant used to trace a single PID only; zero means no filtering

`char LICENSE[] SEC("license") = "Dual BSD/GPL";`
: the program license, **mandatory** to load the program: GPL-compatible licenses unlock the GPL-only helpers such as `bpf_printk()` (`bpf_trace_printk`)

## 1-helloworld: build and run {.code}

```text
$ ./ecc minimal.bpf.c
Compiling bpf object...
Packing ebpf object and config into package.json...

$ sudo ./ecli run package.json
Running eBPF program...
```

In another terminal:

```text
$ sudo cat /sys/kernel/debug/tracing/trace_pipe | grep "BPF triggered sys_enter_write"
<...>-3840345 [010] d... 3220701.101143: bpf_trace_printk: BPF triggered sys_enter_write from PID 3840345.
<...>-3840345 [010] d... 3220701.101143: bpf_trace_printk: BPF triggered sys_enter_write from PID 3840345.
```

If nothing shows up, the tracing subsystem may be disabled — common on some distributions. Enable it with:

```sh
sudo sh -c 'echo 1 > /sys/kernel/debug/tracing/tracing_on'
```

## 4-opensnoop: source code {.code}

`cd 4-opensnoop/` — capture file opens, and filter them with global variables. *Upstream: eunomia-bpf/bpf-developer-tutorial (MIT).*

```c
#define BPF_NO_GLOBAL_DATA
#include <vmlinux.h>
#include <bpf/bpf_helpers.h>

/// @description "Process ID to trace"
const volatile int pid_target = 0;

SEC("tracepoint/syscalls/sys_enter_openat")
int tracepoint__syscalls__sys_enter_openat(struct trace_event_raw_sys_enter* ctx)
{
	u64 id = bpf_get_current_pid_tgid();
	u32 pid = id >> 32;

	if (pid_target && pid_target != pid)
		return false;
	// Use bpf_printk to print the process information
	bpf_printk("Process ID: %d enter sys openat\n", pid);
	return 0;
}

/// "Trace open family syscalls."
char LICENSE[] SEC("license") = "GPL";
```

## 4-opensnoop: build and run {.code}

```text
$ ./ecc opensnoop.bpf.c
INFO [ecc_rs::bpf_compiler] Compiling bpf object...
INFO [ecc_rs::bpf_compiler] Generating package json..
INFO [ecc_rs::bpf_compiler] Packing ebpf object and config into package.json...

$ sudo ./ecli run package.json --pid_target 3840345
Running eBPF program...
```

The `/// @description` comment turns `pid_target` into the `--pid_target` command-line option of `ecli`. Read the output from the trace pipe:

```text
$ sudo cat /sys/kernel/debug/tracing/trace_pipe
nautilus-291971 [003] ...21 168310.139092: bpf_trace_printk: Process ID: 291971 enter sys openat
nautilus-291971 [003] ...21 168310.145850: bpf_trace_printk: Process ID: 291971 enter sys openat
```

## 4-opensnoop: `const volatile` globals

- The global variable `pid_target` is declared **`const volatile`**:
  - `const`: the eBPF program **cannot modify** it — it is read-only from the kernel's point of view
  - `volatile`: tells the compiler that the value **can change before load** (user space sets it), so it must not be constant-folded
- This combination passes **runtime configuration** from user space to the eBPF program: the loader writes the value into the object's `.rodata` section before loading (e.g. `skel->rodata->pid_target = pid;` with a libbpf skeleton) — the verifier then sees it as a known constant
- `pid_target == 0` → `openat` calls of **all** processes are captured; a specific PID → only that process is monitored
- The filtering happens **in the kernel**, which is far more efficient than filtering in user space: no resources wasted sending useless events
- `bpf_get_current_pid_tgid()` returns the PID (thread group ID) and the TID packed into one 64-bit value; shifting right by 32 bits keeps only the PID

## 4-opensnoop: walkthrough {.dense}

- `#define BPF_NO_GLOBAL_DATA`: compatibility with kernels that do not support global data sections (`.data`, `.bss`) for eBPF
- `#include <vmlinux.h>`: kernel type definitions generated from **BTF**, for **CO-RE** (Compile Once – Run Everywhere): the field offsets are relocated to match the running kernel
- `#include <bpf/bpf_helpers.h>`: macros and helpers provided by libbpf (`SEC()`, helper declarations)
- Attaches to the **`sys_enter_openat` tracepoint**: called on every `openat()`
- Reads the current process ID with `bpf_get_current_pid_tgid()`, shifted right to get the PID
- If filtering is active (non-zero `pid_target`), keeps only the events of that PID
- Logs the PID of each event with `bpf_printk()`, readable with `sudo cat /sys/kernel/debug/tracing/trace_pipe`
- `char LICENSE[] SEC("license") = "GPL";` — required to load the code and to use the GPL-only helpers

::: tip
Use case: efficient, selective tracing of `openat` calls system-wide or for one process — a very common base for **activity monitoring, forensics and security auditing** with eBPF.
:::

## 11-bootstrap: the shared event structure {.code}

`cd 11-bootstrap/` — user-space development with **libbpf**, tracing `exec()` and `exit()`. *Upstream: eunomia-bpf/bpf-developer-tutorial (MIT), derived from libbpf-bootstrap (Facebook).*

`bootstrap.h`, shared by the kernel and user-space sides:

```c
#define TASK_COMM_LEN 16
#define MAX_FILENAME_LEN 127

struct event {
	int pid;
	int ppid;
	unsigned exit_code;
	unsigned long long duration_ns;
	char comm[TASK_COMM_LEN];
	char filename[MAX_FILENAME_LEN];
	bool exit_event;
};
```

## 11-bootstrap: maps and the `exec` handler {.xcode}

::: columns
::: column
```c
struct {
	__uint(type, BPF_MAP_TYPE_HASH);
	__uint(max_entries, 8192);
	__type(key, pid_t);
	__type(value, u64);
} exec_start SEC(".maps");

struct {
	__uint(type, BPF_MAP_TYPE_RINGBUF);
	__uint(max_entries, 256 * 1024);
} rb SEC(".maps");

const volatile unsigned long long min_duration_ns = 0;

SEC("tp/sched/sched_process_exec")
int handle_exec(struct trace_event_raw_sched_process_exec *ctx)
{
	struct task_struct *task;
	unsigned fname_off;
	struct event *e;
	pid_t pid;
	u64 ts;

	/* remember time exec() was executed for this PID */
	pid = bpf_get_current_pid_tgid() >> 32;
	ts = bpf_ktime_get_ns();
	bpf_map_update_elem(&exec_start, &pid, &ts, BPF_ANY);
```
:::
::: column
```c
	/* don't emit exec events when minimum duration is specified */
	if (min_duration_ns)
		return 0;

	/* reserve sample from BPF ringbuf */
	e = bpf_ringbuf_reserve(&rb, sizeof(*e), 0);
	if (!e)
		return 0;

	/* fill out the sample with data */
	task = (struct task_struct *)bpf_get_current_task();
	e->exit_event = false;
	e->pid = pid;
	e->ppid = BPF_CORE_READ(task, real_parent, tgid);
	bpf_get_current_comm(&e->comm, sizeof(e->comm));
	fname_off = ctx->__data_loc_filename & 0xFFFF;
	bpf_probe_read_str(&e->filename, sizeof(e->filename), (void *)ctx + fname_off);

	/* successfully submit it to user-space for post-processing */
	bpf_ringbuf_submit(e, 0);
	return 0;
}
```
:::
:::

## 11-bootstrap: the `exit` handler {.xcode}

::: columns
::: column
```c
SEC("tp/sched/sched_process_exit")
int handle_exit(struct trace_event_raw_sched_process_template* ctx)
{
	struct task_struct *task;
	struct event *e;
	pid_t pid, tid;
	u64 id, ts, *start_ts, duration_ns = 0;

	/* get PID and TID of exiting thread/process */
	id = bpf_get_current_pid_tgid();
	pid = id >> 32;
	tid = (u32)id;

	/* ignore thread exits */
	if (pid != tid)
		return 0;

	/* if we recorded start of the process, calculate lifetime duration */
	start_ts = bpf_map_lookup_elem(&exec_start, &pid);
	if (start_ts)
		duration_ns = bpf_ktime_get_ns() - *start_ts;
	else if (min_duration_ns)
		return 0;
	bpf_map_delete_elem(&exec_start, &pid);
```
:::
::: column
```c
	/* if process didn't live long enough, return early */
	if (min_duration_ns && duration_ns < min_duration_ns)
		return 0;

	/* reserve sample from BPF ringbuf */
	e = bpf_ringbuf_reserve(&rb, sizeof(*e), 0);
	if (!e)
		return 0;

	/* fill out the sample with data */
	task = (struct task_struct *)bpf_get_current_task();
	e->exit_event = true;
	e->duration_ns = duration_ns;
	e->pid = pid;
	e->ppid = BPF_CORE_READ(task, real_parent, tgid);
	e->exit_code = (BPF_CORE_READ(task, exit_code) >> 8) & 0xff;
	bpf_get_current_comm(&e->comm, sizeof(e->comm));

	/* send data to user-space for post-processing */
	bpf_ringbuf_submit(e, 0);
	return 0;
}
```
:::
:::

## 11-bootstrap: what it shows

- A **hash map** (`exec_start`) keeps the `exec()` timestamp of each PID, so the `exit` handler can compute the **process lifetime**
- A **ring buffer** (`rb`) streams events to user space: `bpf_ringbuf_reserve()` → fill → `bpf_ringbuf_submit()`, with no copy
- `BPF_CORE_READ(task, real_parent, tgid)` reads kernel structures **portably** (CO-RE relocations)
- `min_duration_ns` is a `const volatile` setting written by the user-space program (`-d` option) before load
- The user-space side (`bootstrap.c`) opens and loads the **skeleton**, attaches the programs, and polls the ring buffer to print each event

::: tip
This example shows how to **combine eBPF programs with user-space programs**: the kernel side collects and filters efficiently, the user-space side processes and presents. With eBPF and libbpf you can build monitoring and performance analysis tools that are more efficient, scalable and safe.
:::

## 11-bootstrap: build and run {.code}

Dependencies:

```sh
sudo apt install clang libelf1 libelf-dev zlib1g-dev
```

Build:

```text
$ ./ecc bootstrap.bpf.c
INFO [ecc_rs::bpf_compiler] Compiling bpf object...
INFO [ecc_rs::bpf_compiler] Generating package json..
INFO [ecc_rs::bpf_compiler] Packing ebpf object and config into package.json...
$ ./bpftool gen skeleton bootstrap.bpf.o > bootstrap.skel.h
$ make
(…)
```

Run (output from the upstream tutorial):

```text
$ sudo ./bootstrap
[sudo] password for yunwei:
TIME     EVENT COMM             PID     PPID    FILENAME/EXIT CODE
03:16:41 EXEC  sh               110688  80168   /bin/sh
03:16:41 EXEC  which            110689  110688  /usr/bin/which
03:16:41 EXIT  which            110689  110688  [0] (0ms)
03:16:41 EXIT  sh               110688  80168   [0] (0ms)
(...)
```

## 16-memleak: attaching the uprobes {.xcode}

`cd 16-memleak/` — monitoring **memory leaks**. *Upstream: eunomia-bpf/bpf-developer-tutorial (MIT), derived from BCC libbpf-tools.*

::: columns
::: column
```c
int attach_uprobes(struct memleak_bpf *skel)
{
	ATTACH_UPROBE_CHECKED(skel, malloc, malloc_enter);
	ATTACH_URETPROBE_CHECKED(skel, malloc, malloc_exit);

	ATTACH_UPROBE_CHECKED(skel, calloc, calloc_enter);
	ATTACH_URETPROBE_CHECKED(skel, calloc, calloc_exit);

	ATTACH_UPROBE_CHECKED(skel, realloc, realloc_enter);
	ATTACH_URETPROBE_CHECKED(skel, realloc, realloc_exit);

	ATTACH_UPROBE_CHECKED(skel, mmap, mmap_enter);
	ATTACH_URETPROBE_CHECKED(skel, mmap, mmap_exit);
```
:::
::: column
```c
	ATTACH_UPROBE_CHECKED(skel, posix_memalign, posix_memalign_enter);
	ATTACH_URETPROBE_CHECKED(skel, posix_memalign, posix_memalign_exit);

	ATTACH_UPROBE_CHECKED(skel, memalign, memalign_enter);
	ATTACH_URETPROBE_CHECKED(skel, memalign, memalign_exit);

	ATTACH_UPROBE_CHECKED(skel, free, free_enter);
	ATTACH_UPROBE_CHECKED(skel, munmap, munmap_enter);

	// the following probes are intentinally allowed to fail attachment

	// deprecated in libc.so bionic
	ATTACH_UPROBE(skel, valloc, valloc_enter);
	ATTACH_URETPROBE(skel, valloc, valloc_exit);

	// deprecated in libc.so bionic
	ATTACH_UPROBE(skel, pvalloc, pvalloc_enter);
	ATTACH_URETPROBE(skel, pvalloc, pvalloc_exit);
	(…)
```
:::
:::

## 16-memleak: how it works {.dense}

- `attach_uprobes()` attaches **uprobes** (user-space probes) to the memory allocation and release functions. Uprobes are a kernel mechanism to set breakpoints at arbitrary locations in user-space programs, for precise observation of their behavior
- Each memory function is traced with **two probes**: one at **entry** and one at **return** (uretprobe). Every call or return triggers a uprobe event, which runs the matching BPF program
- Two macros, `ATTACH_UPROBE` and `ATTACH_URETPROBE`, attach uprobes and uretprobes. Each takes three arguments: the BPF **skeleton** (`skel`), the **function name** to probe, and the name of the **BPF program** to run
- The probes cover the common allocators — `malloc`, `calloc`, `realloc`, `mmap`, `posix_memalign`, `memalign`, `free`, `munmap` — and their return points, plus optional ones such as `valloc`, `pvalloc` and `aligned_alloc`
- Goal: capture **every allocation and release** so the leak detector has the most complete data, including context such as **call stacks** and call counts
- Some functions may be missing or obsolete (`valloc`, `pvalloc`), so their attachment may fail. These failures are **tolerated** (the non-`_CHECKED` macros) and do not stop the program

## 16-memleak: build and run {.code}

Symbol resolution uses the **blazesym** library (v0.2.0 in the upstream tutorial) through its C API (`capi`).

```text
$ make
$ sudo ./memleak
using default object: libc.so.6
using page size: 4096
tracing kernel: true
Tracing outstanding memory allocs...  Hit Ctrl-C to end
[17:17:27] Top 10 stacks with outstanding allocations:
1236992 bytes in 302 allocations from stack
        0 [<ffffffff812c8f43>] <null sym>
        1 [<ffffffff812c8f43>] <null sym>
        2 [<ffffffff812a9d42>] <null sym>
        3 [<ffffffff812aa392>] <null sym>
        4 [<ffffffff810df0cb>] <null sym>
        5 [<ffffffff81edc3fd>] <null sym>
        6 [<ffffffff82000b62>] <null sym>
```

Without `-p`, memleak traces **kernel** allocations (`tracing kernel: true`) through the kmem tracepoints. `<null sym>` means kernel symbols could not be resolved (e.g. `kptr_restrict`).

## 16-memleak: testing with a leaking program {.code}

The repository contains a test program, `test_memleak.c`, that **leaks memory on purpose**. Build and run it to check that memleak detects the leaks:

```text
$ make test_memleak
$ ./test_memleak &
$ sudo ./memleak -p $(pidof test_memleak)
using default object: libc.so.6
using page size: 4096
tracing kernel: false
Tracing outstanding memory allocs...  Hit Ctrl-C to end
[19:31:49] Top 1 stacks with outstanding allocations:
10240 bytes in 5 allocations from stack
        0 [<00005a7ea0a34212>] leak_with_loop+0x1f
        1 [<00005a7ea0a3428e>] main+0x6e
        2 [<00007b4ea482a1ca>] <null sym>
        3 [<00007b4ea482a28b>] __libc_start_main+0x8b
        4 [<00005a7ea0a34105>] _start+0x25
```

The leaking function (`leak_with_loop`) and its caller are resolved from the binary's symbols.

## 19-lsm-connect: source code {.xcode}

`cd 19-lsm-connect/` — security detection and defense with **LSM**. *Upstream: eunomia-bpf/bpf-developer-tutorial (MIT).*

::: columns
::: column
```c
#include "vmlinux.h"
#include <bpf/bpf_core_read.h>
#include <bpf/bpf_helpers.h>
#include <bpf/bpf_tracing.h>

char LICENSE[] SEC("license") = "GPL";

#define EPERM 1
#define AF_INET 2

const __u32 blockme = 16843009; // 1.1.1.1 -> int

SEC("lsm/socket_connect")
int BPF_PROG(restrict_connect, struct socket *sock, struct sockaddr *address, int addrlen, int ret)
{
    // Satisfying "cannot override a denial" rule
    if (ret != 0)
    {
        return ret;
    }

    // Only IPv4 in this example
    if (address->sa_family != AF_INET)
    {
        return 0;
    }
```
:::
::: column
```c
    // Cast the address to an IPv4 socket address
    struct sockaddr_in *addr = (struct sockaddr_in *)address;

    // Where do you want to go?
    __u32 dest = addr->sin_addr.s_addr;
    bpf_printk("lsm: found connect to %d", dest);

    if (dest == blockme)
    {
        bpf_printk("lsm: blocking %d", dest);
        return -EPERM;
    }
    return 0;
}
```
:::
:::

## 19-lsm-connect: how it works (1/2) {.dense}

This program implements a custom restriction on network connections in the kernel, through the **LSM (Linux Security Module) hook** `lsm/socket_connect`. It blocks every connection attempt to the IPv4 address **1.1.1.1**.

- **Includes**:
  - `vmlinux.h`: up-to-date kernel structure definitions generated from BTF, for robust, portable access to the fields of the target kernel
  - `bpf_core_read.h`, `bpf_helpers.h`, `bpf_tracing.h`: macros, helpers and utilities to read kernel memory and declare eBPF sections
- **Definitions**: `EPERM` (the classic *permission denied* error code) and `AF_INET` (IPv4 address family)
- **Constant**: `blockme` holds 1.1.1.1 packed as a 32-bit integer for a fast comparison. 1.1.1.1 = `0x01010101` = **16843009** — a value that reads the same in both byte orders, which is why the example can compare it with the network-order `s_addr` without `bpf_htonl()`

## 19-lsm-connect: how it works (2/2) {.dense}

- `SEC("lsm/socket_connect") int BPF_PROG(restrict_connect, ...)`:
  - called by the kernel (LSM framework) on **every `connect(2)`** attempt, with the socket, a generic `sockaddr` and its length
  - `BPF_PROG` (see `tools/lib/bpf/bpf_tracing.h`) unpacks the arguments; `restrict_connect` is the program name; `ret` is the return value of the **previous LSM check** on this hook
- Logic:
  - if a previous security check already failed (`ret != 0`), return that error: a BPF LSM program **cannot override a denial**
  - if the address is not IPv4, let it through
  - cast to `sockaddr_in` to read `sin_addr`
  - destination 1.1.1.1 → return **`-EPERM`**: the connection is refused; otherwise allowed
- Logging: `bpf_printk()` shows every connection attempt and every block in `trace_pipe`
- Type and use: a **BPF LSM** program. It runs in the `connect()` system call path, **before any packet is sent**, and can accept or deny the operation. Real-world uses: application firewalls, sandboxing, honeypots, LSM-based auditing

## 19-lsm-connect: prerequisites {.code}

BPF LSM requires **Linux 5.7 or later**, built with `CONFIG_BPF_LSM`:

```text
$ grep BPF_LSM /boot/config-$(uname -r)
CONFIG_BPF_LSM=y
```

The `bpf` LSM must also be **enabled at boot**. Check the active LSMs:

```text
$ cat /sys/kernel/security/lsm
landlock,lockdown,yama,integrity,apparmor
```

If `bpf` is missing (as above), add it in `/etc/default/grub`:

```sh
GRUB_CMDLINE_LINUX="lsm=landlock,lockdown,yama,integrity,apparmor,bpf"
```

Then update the GRUB configuration (`sudo update-grub`; the command varies by distribution) and **reboot**.

## 19-lsm-connect: build and test {.code}

```text
$ ecc lsm-connect.bpf.c
Compiling bpf object...
Packing ebpf object and config into package.json...
$ sudo ecli run package.json
```

In another terminal, try to reach 1.1.1.1:

```text
$ ping 1.1.1.1
ping: connect: Operation not permitted
$ curl 1.1.1.1
curl: (7) Couldn't connect to server
$ wget 1.1.1.1
--2023-04-23 08:41:18--  (try: 2)  http://1.1.1.1/
Connecting to 1.1.1.1:80... failed: Operation not permitted.
Retrying.
```

Meanwhile, the `bpf_printk()` output:

```text
$ sudo cat /sys/kernel/debug/tracing/trace_pipe
ping-7054  [000] d...1  6313.430872: bpf_trace_printk: lsm: found connect to 16843009
ping-7054  [000] d...1  6313.430874: bpf_trace_printk: lsm: blocking 16843009
curl-7058  [000] d...1  6316.346582: bpf_trace_printk: lsm: found connect to 16843009
curl-7058  [000] d...1  6316.346584: bpf_trace_printk: lsm: blocking 16843009
wget-7061  [000] d...1  6318.800698: bpf_trace_printk: lsm: found connect to 16843009
wget-7061  [000] d...1  6318.800700: bpf_trace_printk: lsm: blocking 16843009
```

## 20-tc: source code {.xcode}

`cd 20-tc` — **traffic control** (tc). *Upstream: eunomia-bpf/bpf-developer-tutorial (MIT).*

::: columns
::: column
```c
// SPDX-License-Identifier: (LGPL-2.1 OR BSD-2-Clause)
/* Copyright (c) 2022 Hengqi Chen */
#include <vmlinux.h>
#include <bpf/bpf_endian.h>
#include <bpf/bpf_helpers.h>
#include <bpf/bpf_tracing.h>

#define TC_ACT_OK 0
#define ETH_P_IP 0x0800 /* Internet Protocol packet	*/

/// @tchook {"ifindex":1, "attach_point":"BPF_TC_INGRESS"}
/// @tcopts {"handle":1, "priority":1}
SEC("tc")
int tc_ingress(struct __sk_buff *ctx)
{
    void *data_end = (void *)(__u64)ctx->data_end;
    void *data = (void *)(__u64)ctx->data;
    struct ethhdr *l2;
    struct iphdr *l3;

    if (ctx->protocol != bpf_htons(ETH_P_IP))
        return TC_ACT_OK;
```
:::
::: column
```c
    l2 = data;
    if ((void *)(l2 + 1) > data_end)
        return TC_ACT_OK;

    l3 = (struct iphdr *)(l2 + 1);
    if ((void *)(l3 + 1) > data_end)
        return TC_ACT_OK;

    bpf_printk("Got IP packet: tot_len: %d, ttl: %d", bpf_ntohs(l3->tot_len), l3->ttl);
    return TC_ACT_OK;
}

char __license[] SEC("license") = "GPL";
```
:::
:::

## 20-tc: how it works (1/2) {.dense}

A minimal eBPF program attached to the **ingress** hook of the traffic control (tc) subsystem on a network interface. It inspects each incoming IP packet, extracts two IP header fields (**total length** and **TTL**), and prints them to the kernel trace buffer.

- **Execution context**:
  - `SEC("tc")`: program attached to the ingress of an interface, run for **every incoming packet**
  - `struct __sk_buff *ctx`: the packet context (metadata, pointers to the data)
- **Initial checks**:
  - `data` and `data_end` point to the start and end of the packet data — every access must be **bounds-checked** against `data_end`, or the verifier rejects the program
  - first check that the packet protocol (`ctx->protocol`, network byte order) is IPv4 (`ETH_P_IP`, converted with `bpf_htons`)
  - not IP → return `TC_ACT_OK` immediately, without interfering
- **Parsing the Ethernet and IP headers**:
  - `l2 = data;` reads the first bytes as the **Ethernet header**, then checks that the whole header fits in the packet
  - `l3 = (struct iphdr *)(l2 + 1);` moves right after the Ethernet header to the **IP header**, with a new bounds check

## 20-tc: how it works (2/2) {.dense}

- **Field extraction and output**:
  - `bpf_ntohs(l3->tot_len)`: total length of the IP packet, converted from network to host byte order
  - `l3->ttl`: the time-to-live
  - both are printed with `bpf_printk()` for real-time observation in the trace pipe
- **Action**: `return TC_ACT_OK;` lets the packet through unchanged — this program is purely observational
- **License and metadata**: GPL license, to use all kernel helpers. The `@tchook` and `@tcopts` comments are **metadata** read by eunomia-bpf to attach the program automatically; they change nothing in the kernel
- **Processing flow**: packet received on the interface → `tc_ingress` hook → eBPF program → IP fields extracted → TTL and length logged → packet accepted
- **Use**: basic telemetry (passive probing), debugging, statistics, or as a **skeleton** for filtering, marking or counting. Easy to extend to accept/drop/modify packets, or to use maps for counters and deeper analysis

## 20-tc: the traffic control subsystem {.xdense}

- Linux **traffic control (tc)** has been in the kernel for many years. Like iptables/netfilter, it has a user-space program (`tc`) and a kernel framework. It mainly controls how packets are sent and received: rate, ordering and other parameters
- Since **Linux 4.1**, tc can load **eBPF programs as filters** (`cls_bpf`) on its hooks; **direct-action** mode came in Linux 4.4
- In the protocol stack, tc sits at the **link layer**: the `sk_buff` has already been allocated, and tc runs **after XDP**
- tc uses **queues** to hold and organize packets. The queue data structures and their control algorithms are abstracted as a **qdisc** (queueing discipline), with two callbacks to enqueue and dequeue packets. qdiscs can build complex trees of **classes** and **filters**: a filter attached to a qdisc or a class decides, by its return value, whether a packet belongs to a class
- When a packet reaches the top-level qdisc, its enqueue callback runs the filters one by one until one matches; the packet goes to the class that filter points to, and follows that class's qdisc. tc's **classifier-action** mechanism runs the action associated with the matching filter
- In **direct-action** mode, an eBPF filter returns tc actions such as `TC_ACT_OK` or `TC_ACT_SHOT` directly, instead of a class ID handed to a separate action module: the eBPF program both **classifies and acts**
- Thanks to eunomia-bpf's convention of passing libbpf options in comments, the program is attached to the target device with the given options and processes packets through the kernel's `sk_buff`

## 20-tc: build and run {.code}

```text
$ ecc tc.bpf.c
Compiling bpf object...
Packing ebpf object and config into package.json...
$ sudo ecli run ./package.json
```

View the output:

```text
$ sudo cat /sys/kernel/debug/tracing/trace_pipe
node-1254811 [007] ..s1 8737831.671074: 0: Got IP packet: tot_len: 79, ttl: 64
sshd-1254728 [006] ..s1 8737831.674334: 0: Got IP packet: tot_len: 79, ttl: 64
sshd-1254728 [006] ..s1 8737831.674349: 0: Got IP packet: tot_len: 72, ttl: 64
node-1254811 [007] ..s1 8737831.674550: 0: Got IP packet: tot_len: 71, ttl: 64
```

- `"ifindex":1` in `@tchook` is the **loopback** interface (`lo`): change it to watch another interface (`ip link` shows the indexes)
- Without eunomia-bpf: `sudo tc qdisc add dev eth0 clsact` then `sudo tc filter add dev eth0 ingress bpf da obj tc.bpf.o sec tc`

## 21-xdp: source code {.code}

`cd 21-xdp` — **programmable packet processing** with XDP. *Upstream: eunomia-bpf/bpf-developer-tutorial (MIT).*

```c
#include "vmlinux.h"
#include <bpf/bpf_helpers.h>

/// @ifindex 1
/// @flags 0
/// @xdpopts {"old_prog_fd":0}
SEC("xdp")
int xdp_pass(struct xdp_md* ctx) {
    void* data = (void*)(long)ctx->data;
    void* data_end = (void*)(long)ctx->data_end;
    int pkt_sz = data_end - data;

    bpf_printk("packet size is %d", pkt_sz);
    return XDP_PASS;
}

char __license[] SEC("license") = "GPL";
```

## 21-xdp: how it works {.dense}

An **XDP** (eXpress Data Path) program attached to the receive path of a network interface. It computes the size of each received packet and prints it to the kernel trace buffer, **without modifying or filtering** anything: all traffic passes.

- **Includes**: `vmlinux.h` (kernel structure definitions generated from BTF), `bpf_helpers.h` (standard macros and helpers)
- **Metadata**: `@ifindex`, `@flags`, `@xdpopts` are annotations used by eunomia-bpf to attach the program; they do not affect the logic
- **Section and prototype**: `SEC("xdp")` attaches the function to an XDP hook (before any IP processing on the interface); `int xdp_pass(struct xdp_md* ctx)` is called for each packet, `ctx` gives the buffer bounds
- **Packet walk**: `ctx->data` and `ctx->data_end` point to the start and end of the packet; `pkt_sz = data_end - data` is its size in bytes
- **Logging**: `bpf_printk("packet size is %d", pkt_sz)` → readable in the trace pipe
- **Return**: `XDP_PASS` hands the packet to the normal Linux network stack, untouched — the "default" XDP verdict
- **License**: mandatory to use all kernel helpers

## 21-xdp: why it matters {.dense}

- **Minimal XDP pattern**: perfect to check that an XDP workflow works end to end (loading on the interface, collecting traces, …)
- **Performance**: the program runs **before the network stack**, which makes it very efficient for telemetry, and a natural first step toward filtering, redirection or packet rewriting
- **Safety**: no header parsing and no access to the packet buffer, so no risk of out-of-bounds access — safe even on critical systems
- **Extensible**: count, filter, redirect, mark, add BPF maps…

## XDP in a nutshell {.dense}

- A **high-performance programmable datapath** in the Linux kernel, for packet processing at the network interface level. eBPF programs are attached directly to the **network device drivers** and process packets **before they reach the kernel network stack**
- Very efficient, very low latency: ideal for **DDoS protection**, **load balancing** and **traffic filtering**. XDP can reach **24 million packets per second (Mpps) per core** (packet drop benchmark of the original XDP paper)
- It runs below the traditional Linux networking layers (socket filters, tc, netfilter), in the **softirq context of the NIC driver**, and processes packets before the kernel allocates the `sk_buff` structure that represents packets in Linux
- A good trade-off between performance and ease of use: it keeps the safety and reliability of the Linux kernel while offering the flexibility of programmable eBPF. With eunomia-bpf's annotation-based passing of libbpf options, the custom XDP program runs on the target device with the specified options

## 21-xdp: build and run {.code}

```text
$ ecc xdp.bpf.c
Compiling bpf object...
Packing ebpf object and config into package.json...
$ sudo ecli run package.json
```

View the output:

```text
$ sudo cat /sys/kernel/tracing/trace_pipe
node-1939      [000] d.s11  1601.190413: bpf_trace_printk: packet size is 177
node-1939      [000] d.s11  1601.190479: bpf_trace_printk: packet size is 66
ksoftirqd/1-19 [001] d.s.1  1601.237507: bpf_trace_printk: packet size is 66
node-1939      [000] d.s11  1601.275860: bpf_trace_printk: packet size is 344
```

- `@ifindex 1` is the **loopback** interface: change it to another interface index to see real traffic
- Without eunomia-bpf: `sudo ip link set dev eth0 xdp obj xdp.bpf.o sec xdp` (see the XDP memo slide)

# X. BCC

## BCC: the BPF Compiler Collection

::: columns
::: {.column width="38%"}
![](diagrams/c-bcc-architecture.svg)
:::
::: column
- **BCC** is a powerful and approachable framework to write and deploy eBPF programs on Linux
- The kernel-side code is written in **C**; the user-space side, which loads it and reads the results, in **Python** (or Lua, C++)
- It relies on **LLVM/Clang** to compile the eBPF code **at run time**, on the target machine — no kernel module needed, with safe and advanced observability and instrumentation
- Sources: <https://github.com/iovisor/bcc>
:::
:::

## eBPF front ends {.xdense .tight}

There are several front ends for eBPF. Brendan Gregg's summary (2019) recommends starting with **bcc** and **bpftrace**:

| Front end | Difficulty | Pros | Cons | References |
|---|---|---|---|---|
| **Raw BPF** | Brutal | Precise control | Extremely difficult | Kernel source: `struct bpf_insn prog` in `samples/bpf/sock_example.c` |
| **C** | Hard | Builds standalone binaries | Difficult | Kernel source: `samples/bpf/tracex1_kern.c` and `tracex1_user.c` |
| **perf** | Hard | Uses perf features: custom events, stack walking | Hard, not well documented yet | `perf` documentation |
| **bcc** | Moderate | Custom output, CO-RE binaries (libbpf-tools), large community, production use (e.g. Facebook, Netflix) | Verbose | <https://github.com/iovisor/bcc> |
| **bpftrace** | Easy | Powerful one-liners, many features, fast-growing community, production use (e.g. Netflix, Facebook) | Some limits on code and output | <https://github.com/bpftrace/bpftrace> |
| **ply** | Easy | Concise, efficient commands; small binary for embedded systems | Limited code and output control | <https://github.com/iovisor/ply> |

::: credit
Translated from Brendan Gregg, "Learn eBPF Tracing: Tutorial and Examples" (2019)
:::

## Comparing front ends and built-in tracers {.shot}

Three axes — ease of use, scope and capability, maturity — compared with Linux's built-in tracers (ftrace, perf):

![](images/c-ebpf-tracing-landscape-2019.jpg)

::: credit
Brendan Gregg, "The eBPF Tracing Landscape, Jan 2019"
:::

## Life cycle of a BPF program {.dense}

::: columns
::: {.column width="45%"}
![](images/c-bpf-compile-flow.jpg)
:::
::: column
- **Clang** is the reference BPF compiler: just select the `bpf` target. LLVM has supported BPF since **version 3.7** (2015). The output is an **object file** containing BPF bytecode
- The program is loaded into the kernel with the **`bpf()` system call**
- The **verifier** checks it for correctness and safety, then the **JIT compiler** translates the BPF instructions into native machine code
- `bpf()` actually covers many operations around loading (maps, attaching, pinning, …)
- In practice you rarely compile BPF this way by hand: you use one of the tools and frameworks of the next sections, or a higher-level layer built on top of them
:::
:::

## BCC internals {.image}

![](images/c-bcc-internals.jpg)

1\. generate BPF bytecode · 2. load it into the kernel (verifier) · 3. the program emits per-event data (`perf_output`) or updates **maps** read asynchronously as statistics

::: credit
Brendan Gregg
:::

## Installing BCC (Debian/Ubuntu) {.code}

```text
$ sudo apt-cache search bcc | grep -i bpf
bpfcc-tools - tools for BPF Compiler Collection (BCC)
bpftrace - high-level tracing language for Linux eBPF
libbpfcc - shared library for BPF Compiler Collection (BCC)
libbpfcc-dev - shared library for BPF Compiler Collection (BCC)
python3-bpfcc - Python 3 wrappers for BPF Compiler Collection (BCC)
bpfcc-introspection - tool to help introspect BPF programs
bpfcc-lua - Standalone tool to run BCC tracers written in Lua
golang-github-iovisor-gobpf-dev - Go bindings for creating BPF programs
libbpf-tools - tools for BPF Compiler Collection based on libbpf (BTF and CO-RE)
```

```sh
sudo apt install bpfcc-tools bpfcc-introspection libbpf-tools
```

- On Debian/Ubuntu the BCC tools are suffixed with `-bpfcc`: `execsnoop-bpfcc`, `opensnoop-bpfcc`, `tcpconnect-bpfcc`, `biolatency-bpfcc`, …
- `libbpf-tools` ships the **CO-RE** rewrites of the same tools (no Clang needed at run time)

## Technical introduction to BCC {.dense}

- eBPF runs **safe code inside the Linux kernel** in response to events (probes, tracepoints, network hooks, …)
- BCC is a set of **tools and libraries** that make it easier to write, compile, load and manage eBPF programs
- The BCC development process:
  - write the **eBPF program in C**; it is compiled to bytecode
  - write a **user-space program** (usually Python) that loads the bytecode into the kernel, **attaches** the programs to the desired hooks (kprobes, uprobes, tracepoints, sockets, …) and **collects** the data
- BCC provides abstractions for **maps** (data structures shared between kernel and user space), event collection through **perf buffers** (and ring buffers on kernels ≥ 5.8), and simplified access to kernel features
- The result: **non-intrusive**, safe, efficient and dynamic instrumentation for profiling, monitoring, security and troubleshooting

## Building and running a BCC example

1. **Write the eBPF program**: C code embedded **as a string** in the Python (or Lua) script
2. **Load and compile**: at run time, the BCC library (`from bcc import BPF`) hands the C string to Clang/LLVM (**installed on the machine**) and compiles it to eBPF bytecode for the running kernel
3. **Inject into the kernel**: the BCC front end loads the bytecode with the `bpf()` system call and attaches it to the requested hook (kprobe, tracepoint, …)
4. **User/kernel interaction**: the Python code reads maps and buffers filled by the eBPF code (e.g. a hash map, or log lines)
5. **No static binary**: the script stays a script — execution depends on BCC, LLVM/Clang, the kernel headers and the Python runtime being installed

## Example: hello world with a kprobe {.code}

```python
from bcc import BPF

prog = """
int hello(void *ctx) {
    bpf_trace_printk("Hello, World!\\n");
    return 0;
}
"""

b = BPF(text=prog)
# the syscall symbol is arch-specific (e.g. __x64_sys_clone): let BCC resolve it
b.attach_kprobe(event=b.get_syscall_fnname("clone"), fn_name="hello")
b.trace_print()
```

- The `prog` string is compiled **when `BPF(text=prog)` is called** — there is no ahead-of-time compilation
- `trace_print()` reads `/sys/kernel/tracing/trace_pipe` and prints each message
- Run it as root: `sudo python3 hello.py`, then start any process in another terminal

## Manual compilation for special cases

- In some advanced cases (very complex eBPF code, code shared between several tools) you can compile the C code yourself with Clang:

```sh
clang -O2 -g -target bpf -c myprog.c -o myprog.o
```

- This is the **libbpf / bpftool / iproute2** workflow, not the classic BCC workflow, which is **100 % dynamic**

::: tip
**In short:** with BCC, eBPF compilation always happens **at run time**, through LLVM, **on the target machine**. Scripts stay as source, but require Clang/LLVM and the kernel headers on every host — which is why production tools are moving to **libbpf + CO-RE** (compile once, run everywhere).
:::

## BCC examples are not "compiled" ahead of time

- BCC examples are generally **not compiled** in the classic sense before they run
- They rely on **dynamic compilation** driven by the BCC front end (Python, C++ or Lua):
  - the eBPF code is embedded as a **character string** in the user program
  - BCC compiles it **on the fly** to bytecode with LLVM/Clang when the script starts
  - the kernel then verifies it and **JIT-compiles** it to native code
- Consequences: a start-up delay of a few hundred milliseconds to seconds, Clang's memory footprint on the host, and a dependency on matching kernel headers

## Example: tracing `write()` from a tracepoint {.xcode}

The same program in the two styles. **BCC** (C string embedded in Python):

```c
TRACEPOINT_PROBE(syscalls, sys_enter_write) {
    u32 pid = bpf_get_current_pid_tgid() >> 32;
    bpf_trace_printk("Syscall write from PID %d\n", pid);
    return 0;
}
```

**libbpf** style (compiled ahead of time with `clang -target bpf`, loaded by a C loader or `bpftool`):

```c
#include <linux/bpf.h>
#include <bpf/bpf_helpers.h>

SEC("tp/syscalls/sys_enter_write")
int handle_write(void *ctx) {
    int pid = bpf_get_current_pid_tgid() >> 32;
    bpf_printk("Syscall write from PID %d\n", pid);
    return 0;
}

char LICENSE[] SEC("license") = "GPL";
```

In both cases the messages are read from the kernel trace pipe.

## Example: counting UDP packets per port with XDP (1/2) {.xcode}

`udp_counter.c` (BCC dialect): count UDP packets per destination port.

```c
#include <linux/bpf.h>
#include <linux/if_ether.h>
#include <linux/ip.h>
#include <linux/udp.h>

BPF_HASH(counter, u16, u64);

int udp_counter(struct xdp_md *ctx) {
    void *data = (void *)(long)ctx->data;
    void *data_end = (void *)(long)ctx->data_end;
    struct ethhdr *eth = data;

    if ((void *)eth + sizeof(*eth) <= data_end) {
        if (eth->h_proto == __constant_htons(ETH_P_IP)) {
            struct iphdr *ip = data + sizeof(*eth);
            if ((void *)ip + sizeof(*ip) <= data_end && ip->protocol == IPPROTO_UDP) {
                /* assumes no IP options (ihl == 5) */
                struct udphdr *udp = (void *)ip + sizeof(*ip);
                if ((void *)udp + sizeof(*udp) <= data_end) {
                    u16 dport = bpf_ntohs(udp->dest);   /* host byte order */
                    counter.increment(dport);
                }
            }
        }
    }
    return XDP_PASS;
}
```

## Example: counting UDP packets per port with XDP (2/2) {.xcode}

The Python user program loads, attaches and prints the results:

```python
from bcc import BPF

b = BPF(src_file="udp_counter.c")
fn = b.load_func("udp_counter", BPF.XDP)
device = "lo"
b.attach_xdp(device, fn, 0)

try:
    b.trace_print()            # wait until Ctrl-C
except KeyboardInterrupt:
    counter = b.get_table("counter")
    for k, v in counter.items():
        print("Port: {}, Count: {}".format(k.value, v.value))

b.remove_xdp(device, 0)
```

- Flag `0` lets the kernel choose the XDP mode (native if the driver supports it, otherwise generic); `BPF.XDP_FLAGS_SKB_MODE` forces generic mode
- Test it: `nc -u 127.0.0.1 5353` in another terminal, type a few lines, then Ctrl-C the script
- In the C code, every pointer is checked against `data_end` **before** it is dereferenced: without these bounds checks, the verifier rejects the program

## BCC: common uses

- Tracing **system calls**, kernel functions and I/O events
- Collecting **network statistics** (XDP, socket filters)
- **Debugging and monitoring in production** with low overhead
- **Inline analysis and filtering** of network packets
- Computing **histograms in the kernel** (latency, sizes) and exporting only the summary
- Ready-made tools to start with: `execsnoop`, `opensnoop`, `biolatency`, `tcpconnect`, `tcplife`, `runqlat`, `profile`, `trace`, `argdist`

# XI. bpftrace

## bpftrace

- **bpftrace** is a **high-level language** and command-line tool designed to make it easy to write and deploy eBPF scripts for **observability**, system monitoring and **debugging in production** on Linux
- Engineers trace kernel and user-space events **dynamically**, with an **awk/C/DTrace-like** syntax and **without writing C**, while keeping eBPF's safety and performance
- Project: <https://github.com/bpftrace/bpftrace>

## Technical introduction to bpftrace

- bpftrace compiles its scripts **dynamically** into eBPF bytecode through LLVM and loads that bytecode into the kernel, using the native BPF mechanisms (kprobes, uprobes, tracepoints, perf events, …)
- Expressive syntax — each probe has:
  - an **event source** (e.g. `kprobe:vfs_read`)
  - an optional **filter** (`/pid == 1234/`)
  - an **action block** run every time a matching event occurs
- Well suited to interactive exploration, targeted troubleshooting and collecting **real-time metrics** with little impact on the system
- No kernel rebuild, no C, no explicit handling of maps, buffers or kernel resources
- Results are printed to the console, or exported (`-f json`)

## Installation and usage {.code}

```text
$ sudo apt-cache search bpftrace
bpftrace - high-level tracing language for Linux eBPF
elpa-bpftrace-mode - simple major mode for bpftrace scripts
$ sudo apt install bpftrace
```

```text
$ bpftrace --help
USAGE:
    bpftrace [options] filename
    bpftrace [options] - <stdin input>
    bpftrace [options] -e 'program'

TROUBLESHOOTING OPTIONS:
    -v                      verbose messages
    -vv                     more verbose messages (max 2)
    -d                      (dry run) debug info
    -dd                     (dry run) verbose debug info
    --emit-elf FILE         (dry run) generate ELF file with bpf programs and write to FILE
    --emit-llvm FILE        write LLVM IR to FILE.original.ll and FILE.optimized.ll
```

## `bpftrace --help`: options {.xcode}

```text
OPTIONS:
    -q                      keep messages quiet
    -B MODE                 output buffering mode ('full', 'none')
    --info                  Print information about kernel BPF support
    -f FORMAT               output format ('text', 'json')
    -k                      emit a warning when a bpf helper returns an error (except read functions)
    -o file                 redirect bpftrace output to file
    -kk                     check all bpf helper functions
    -e 'program'            execute this program
    -V, --version           bpftrace version
    -h, --help              show this help message
    --no-warnings           disable all warning messages
    -I DIR                  add the directory to the include search path
    --include FILE          add an #include file before preprocessing
    -l [search]             list probes
    -p PID                  enable USDT probes on PID
    -c 'CMD'                run CMD and enable USDT probes on resulting process
    --usdt-file-activation
                            activate usdt semaphores based on file path
    --unsafe                allow unsafe builtin functions
```

(Help text of bpftrace 0.20, as shipped with Ubuntu 24.04; newer releases add options.)

## `bpftrace --help`: environment and examples {.xcode}

```text
ENVIRONMENT:
    BPFTRACE_BTF                      [default: none] BTF file
    BPFTRACE_CACHE_USER_SYMBOLS       [default: auto] enable user symbol cache
    BPFTRACE_CPP_DEMANGLE             [default: 1] enable C++ symbol demangling
    BPFTRACE_DEBUG_OUTPUT             [default: 0] enable bpftrace's internal debugging outputs
    BPFTRACE_KERNEL_BUILD             [default: /lib/modules/$(uname -r)] kernel build directory
    BPFTRACE_KERNEL_SOURCE            [default: /lib/modules/$(uname -r)] kernel headers directory
    BPFTRACE_LOG_SIZE                 [default: 1000000] log size in bytes
    BPFTRACE_MAX_BPF_PROGS            [default: 512] max number of generated BPF programs
    BPFTRACE_MAX_CAT_BYTES            [default: 10k] maximum bytes read by cat builtin
    BPFTRACE_MAX_MAP_KEYS             [default: 4096] max keys in a map
    BPFTRACE_MAX_PROBES               [default: 512] max number of probes
    BPFTRACE_MAX_STRLEN               [default: 64] bytes on BPF stack per str()
    BPFTRACE_MAX_TYPE_RES_ITERATIONS  [default: 0] number of levels of nested field accesses for tracepoint args
    BPFTRACE_PERF_RB_PAGES            [default: 64] pages per CPU to allocate for ring buffer
    BPFTRACE_STACK_MODE               [default: bpftrace] Output format for ustack and kstack builtins
    BPFTRACE_STR_TRUNC_TRAILER        [default: '..'] string truncation trailer
    BPFTRACE_VMLINUX                  [default: none] vmlinux path used for kernel symbol resolution

EXAMPLES:
bpftrace -l '*sleep*'
    list probes containing "sleep"
bpftrace -e 'kprobe:do_nanosleep { printf("PID %d sleeping...\n", pid); }'
    trace processes calling sleep
bpftrace -e 'tracepoint:raw_syscalls:sys_enter { @[comm] = count(); }'
    count syscalls by process name
```

## Common bpftrace examples (1/4) {.xcode}

**Discover the available probes:**

```sh
bpftrace -l 'tracepoint:syscalls:sys_enter_*'
```

→ lists every syscall tracepoint you can attach a script to.

**Hello world:**

```sh
bpftrace -e 'BEGIN { printf("hello world\n"); }'
```

→ prints "hello world" when the script starts.

**Files opened by every process:**

```sh
bpftrace -e 'tracepoint:syscalls:sys_enter_openat { printf("%s %s\n", comm, str(args->filename)); }'
```

→ process name (`comm`) and path of each file opened. C libraries call **`openat()`**: `sys_enter_open` alone misses almost everything.

## Common bpftrace examples (2/4) {.code}

**Count system calls per process:**

```sh
bpftrace -e 'tracepoint:raw_syscalls:sys_enter { @[comm] = count(); }'
```

→ keeps a counter of system calls per command name; printed on Ctrl-C.

**Bytes read per process:**

```sh
bpftrace -e 'tracepoint:syscalls:sys_exit_read /args->ret/ { @[comm] = sum(args->ret); }'
```

→ sum of the bytes actually returned by `read()`, per process.

**Histogram of `read()` sizes:**

```sh
bpftrace -e 'tracepoint:syscalls:sys_exit_read { @[comm] = hist(args->ret); }'
```

→ a power-of-2 histogram of read sizes per process (negative values are errors).

## Common bpftrace examples (3/4) {.code}

**Latency histogram of VFS reads:**

```sh
bpftrace -e 'kprobe:vfs_read { @start[tid] = nsecs; }
  kretprobe:vfs_read /@start[tid]/ { @ns[comm] = hist(nsecs - @start[tid]); delete(@start[tid]); }'
```

→ time spent in `vfs_read()`, per command: I/O latency as seen by the VFS.

**Context switches by kernel stack:**

```sh
bpftrace -e 'tracepoint:sched:sched_switch { @[kstack] = count(); }'
```

## Common bpftrace examples (4/4) {.code}

**Stack profiling at 99 Hz** (99, not 100, to avoid lock-step with timer activity):

```sh
bpftrace -e 'profile:hz:99 { @[kstack] = count(); }'
```

**Page faults per process:**

```sh
bpftrace -e 'software:faults:1 { @[comm] = count(); }'
```

**User-space function (uprobe)** in a locally built `a.out`:

```sh
bpftrace -e 'uprobe:./a.out:main { printf("entering main()\n"); }'
```

## Typical use cases

- **Non-intrusive, targeted** observation of system calls, kernel and user functions, memory or network events
- **Ad-hoc instrumentation** of third-party applications, without modifying or rebuilding them
- General **profiling**, or micro-benchmarking of important transitions in the kernel
- **Debugging** system or application anomalies; visualizing **latency distributions** and the frequency of rare events
- For system administrators, kernel developers and SREs who want eBPF's power with **minimal complexity** and immediately usable results

## Language syntax and structures

bpftrace is inspired by **DTrace** and provides:

- **Aggregations** and associative maps: `@my_map[key] = count();`
- **Histograms**: `hist()` (power of 2) and `lhist()` (linear)
- **Kernel and user stack** profiling: `@[kstack] = count();`, `@[ustack] = count();`
- **Filters** `/condition/` on arguments, context, PID, cgroup, …
- **Intervals** (`interval:s:1`) for periodic reporting or cleanup
- **Script files** (`.bt`) executed directly
- **Start and end** actions: `BEGIN { … }` and `END { … }`
- Built-in variables: `pid`, `tid`, `comm`, `nsecs`, `cgroup`, `args`, `retval`, `arg0`…`argN`

## Advanced examples (1/3) {.code}

**Targeted user-space CPU profiling** (flame graph input):

```sh
sudo bpftrace -e 'profile:hz:99 /comm == "python3"/ { @[ustack] = count(); }'
```

→ continuously samples the user stacks of one program: ideal to build a **flame graph** and explain a CPU saturation in production.

**Detect access to a sensitive file:**

```sh
sudo bpftrace -e 'tracepoint:syscalls:sys_enter_openat
  /str(args->filename) == "/etc/shadow"/ {
    printf("ALERT: %s (pid=%d) tried to open /etc/shadow\n", comm, pid);
  }'
```

→ real-time alert script, useful for security monitoring and forensics. Note: it matches the **exact string** passed by the program — a relative path or a symlink bypasses it.

## Advanced examples (2/3) {.code}

**TCP bytes sent per PID:**

```sh
sudo bpftrace -e 'kprobe:tcp_sendmsg { @bytes[pid] = sum(arg2); }
  END { print(@bytes, 5); clear(@bytes); }'
```

→ `arg2` is the `size` argument of `tcp_sendmsg()`; prints the **top 5** senders on exit.

**Block I/O size distribution:**

```sh
sudo bpftrace -e 'tracepoint:block:block_rq_complete { @bytes = hist(args->nr_sector * 512); }'
```

→ distribution of **I/O sizes** (not latency) at completion: useful for storage tuning.

**Hot kernel stacks:**

```sh
sudo bpftrace -e 'profile:hz:99 { @[kstack] = count(); }'
```

→ where the CPU spends its time **in the kernel**.

## Advanced examples (3/3) {.xcode}

**Who calls `mmap()` too often** — filter one PID, count by mapping length, stop after one second:

```sh
sudo bpftrace -e 'kprobe:do_mmap /pid == 31316/ { @[arg2] = count(); }
  interval:s:1 { exit(); }'
```

**Files opened inside one cgroup** (containers, cloud):

```sh
sudo bpftrace -e 'tracepoint:syscalls:sys_enter_openat
  /cgroup == cgroupid("/sys/fs/cgroup/system.slice/docker.service")/ {
    printf("%s\n", str(args->filename)); }'
```

→ use the cgroup v2 path (`/sys/fs/cgroup/...`); `/sys/fs/cgroup/unified/...` only exists on hybrid cgroup v1/v2 systems.

**Per-second report** of the total number of system calls (to spot micro-bursts):

```sh
sudo bpftrace -e 'tracepoint:raw_syscalls:sys_enter { @ = count(); }
  interval:s:1 { print(@); clear(@); }'
```

## Best practices {.dense}

- **Check the kernel version**: 4.9 is the bare minimum; **5.x or later** is strongly preferred for recent features and richer probes
- **BTF**: on kernels built with `CONFIG_DEBUG_INFO_BTF=y` (most distributions since 2020–2021), bpftrace knows the kernel structures without headers; `kfunc`/`kretfunc` (now called **`fentry`/`fexit`**) require BTF and kernel ≥ 5.5. Kernel headers are only needed on kernels without BTF
- **Limit the scope** to protect production: filter by PID, process name, cgroup, etc.; avoid probing very hot functions without a filter
- **Clear maps** explicitly (`clear()`, `delete()`) in long-running or interval-based reports
- Reuse the ready-made **tool scripts** shipped with bpftrace (`/usr/share/bpftrace/tools/` upstream; `/usr/sbin/*.bt` on Debian/Ubuntu): `biolatency.bt`, `opensnoop.bt`, `tcpconnect.bt`, `runqlat.bt`, …
- **Automate**: export results (`-f json`) to Prometheus or Grafana for continuous monitoring

## Automating with `.bt` scripts {.xcode}

`disklatency.bt` — block I/O latency, reported every 5 seconds:

```c
#!/usr/bin/env bpftrace
tracepoint:block:block_rq_issue
{
    @start[args->dev, args->sector] = nsecs;
}

tracepoint:block:block_rq_complete
/@start[args->dev, args->sector]/
{
    @usecs = lhist((nsecs - @start[args->dev, args->sector]) / 1000, 0, 100000, 1000);
    delete(@start[args->dev, args->sector]);
}

interval:s:5
{
    print(@usecs);
    clear(@usecs);
}
```

Run it with `sudo bpftrace disklatency.bt` (or `chmod +x` it and run it directly).

::: tip
Issue and completion **tracepoints**, matched by device and sector, are stable across kernel versions (`blk_account_io_*` functions are inlined on recent kernels).
:::

## bpftrace: summary

- bpftrace makes **diagnosis, troubleshooting and system auditing** efficient, from the kernel up to user space
- A short learning curve, and almost unlimited possibilities
- The usual progression:
  1. **one-liners** to explore
  2. **`.bt` scripts** for recurring questions
  3. **libbpf / Go / Rust** programs when you need a long-running, packaged tool

# XII. bpftool

## bpftool

- **bpftool** is the official command-line tool to **query, manipulate, diagnose and orchestrate** the eBPF subsystem of Linux
- It is maintained in the kernel tree (`tools/bpf/bpftool`) and mirrored at <https://github.com/libbpf/bpftool>
- It drives every BPF object — **programs, maps, BTF, links, cgroups**, … — and manages their life cycle, from live inspection to very low-level debugging
- Essential for kernel developers, advanced DevSecOps engineers and SREs who use eBPF every day

## Technical introduction to bpftool {.dense}

- **Inspect and manage** the eBPF programs loaded in the kernel and their **maps** (hash, array, perf event, ring buffer, …): show, attach, detach
- **Load** ELF objects containing eBPF bytecode; dump the **translated** (post-verifier) or **JIT-compiled** native code
- **BTF** (BPF Type Format): inspect type information and generate the **`vmlinux.h`** header used for CO-RE development
- **Generate skeletons** (`bpftool gen skeleton`) that embed an object file in a C header for libbpf loaders
- Run a program on test input (**`prog run`**, a.k.a. `BPF_PROG_TEST_RUN`), reuse existing maps, attach programs to many hooks (tc, XDP, cgroup, tracepoints, …) and act on objects **pinned** in bpffs
- Show **statistics** (`run_cnt`, `run_time_ns` once `kernel.bpf_stats_enabled=1`)
- Read-only commands are safe in production; everything is **scriptable** (`-j` JSON output) for CI/CD pipelines — but loading, attaching and map updates change the running kernel's behavior: treat them like any production change

## `bpftool --help` {.code}

```text
$ bpftool --help
Usage: bpftool [OPTIONS] OBJECT { COMMAND | help }
       bpftool batch file FILE
       bpftool version

       OBJECT := { prog | map | link | cgroup | perf | net | feature | btf | gen | struct_ops | iter }
       OPTIONS := { {-j|--json} [{-p|--pretty}] | {-d|--debug} |
                    {-V|--version} }
```

- Every object has its own help: `bpftool prog help`, `bpftool map help`, `bpftool net help`, …
- Most commands need **root** (or `CAP_BPF` + `CAP_PERFMON`/`CAP_NET_ADMIN`)

## bpftool in practice: listing and inspecting {.code}

```sh
bpftool prog show            # all loaded eBPF programs
bpftool map show             # all maps
bpftool btf show             # BTF objects (kernel, modules, programs)
bpftool link show            # links (program attachments)
bpftool net show             # programs attached to network hooks (XDP, tc, flow dissector, netfilter)
bpftool net show dev eth0    # ... for one interface
bpftool perf show            # tracing programs attached through perf (kprobes, uprobes, tracepoints)
bpftool cgroup tree          # programs attached to cgroups
bpftool feature probe        # what the running kernel supports (program/map types, helpers)
```

Add `-j -p` to any of them for pretty-printed JSON.

## bpftool in practice: loading and testing {.code}

**Load** an ELF program and pin it, **reusing existing maps** (by index or by name):

```sh
bpftool prog load myprog.o /sys/fs/bpf/myprog \
    map idx 0 id 42 \
    map name mymap pinned /sys/fs/bpf/sharedmap
```

**Load all programs** of one ELF object (useful for tail calls):

```sh
bpftool prog loadall foo.o /sys/fs/bpf/foo_dir
```

**Test run** a program on input data read from a file:

```sh
bpftool prog run id <id> data_in packet.bin data_out out.bin repeat 3
```

`data_in` takes a **file** (`-` for standard input), not inline hex bytes. Supported mostly for networking programs (XDP, tc, socket filter).

## bpftool in practice: debugging and maps {.code}

**Debugging, analysis, reverse engineering:**

```sh
bpftool prog dump jited id 7            # native code produced by the JIT
bpftool prog dump xlated id 7 linum     # eBPF code with source line numbers (needs BTF/-g)
bpftool prog dump xlated id 7 visual > prog.dot   # control-flow graph (Graphviz)
```

**Direct map manipulation** (here map id 15):

```sh
bpftool map update id 15 key hex 01 00 00 00 value hex 3f 00 00 00 00 00 00 00
bpftool map lookup id 15 key hex 01 00 00 00
bpftool map dump id 15
```

Keys and values must have **exactly** the map's key and value sizes (here 4 and 8 bytes).

**Create a map** and pin it:

```sh
bpftool map create /sys/fs/bpf/testmap type hash key 8 value 8 entries 256 name testmap
```

## bpffs: pinning BPF objects {.code}

**Pin** a program so that it outlives the process that loaded it:

```sh
bpftool prog pin id 7 /sys/fs/bpf/my-pinned-prog
```

**Unpin** it — pins are files, remove them with `rm`:

```sh
rm /sys/fs/bpf/my-pinned-prog
```

(`bpftool prog detach` is a different operation: it detaches a program from an attach point, e.g. a cgroup or a sockmap.)

Pins live in **memory**: they survive process exits, **not reboots**.

**Generate the BTF header** for development (`vmlinux.h`, all kernel types):

```sh
bpftool btf dump file /sys/kernel/btf/vmlinux format c > vmlinux.h
```

## Best practices and advanced scenarios

- **Pin** long-lived objects under **`/sys/fs/bpf`** to share them between processes and tools
- Compile your programs **with BTF** (`clang -g -O2 -target bpf`) for richer debugging with bpftool (line numbers, map contents with field names)
- For network analysis, filter by interface and hook type (TC / XDP) with `bpftool net`
- Attaching and detaching programs **at run time** is the modern way to manage eBPF in production — keep the operations **scripted and reviewed**
- Integrate bpftool into **CI/CD or monitoring** scripts to check the state of the BPF subsystem
- `bpftool prog help`, `bpftool map help`, … are very complete for self-discovery

::: tip
bpftool is the main instrument of every eBPF power user for auditing, monitoring, debugging and automated deployment: a complete view and fine control of the kernel's BPF space, **without writing C or user-space API code**.
:::

## Building bpftool from the kernel sources

We now **build bpftool** from the sources of the running GNU/Linux kernel, then test the complete eBPF tool chain with a minimal XDP program.

- Why build it? The `bpftool` packaged by the distribution may be **missing** for a custom or OEM kernel, or **older** than the kernel's features
- Alternative: build the standalone mirror (<https://github.com/libbpf/bpftool>, with `git clone --recurse-submodules`)
- The whole procedure is scripted in the repository: **`labs/tools/build-bpftool.sh`**

## Build dependencies {.code}

```sh
sudo apt install linux-headers-$(uname -r) linux-tools-$(uname -r) libbpf-dev \
    linux-libc-dev gcc make flex bison libjson-c-dev libelf-dev \
    linux-tools-common linux-tools-generic build-essential dpkg-dev
```

- `dpkg-dev` provides `dpkg-source`, used to unpack the Ubuntu kernel source package
- `libelf-dev`, `zlib1g-dev` (pulled in by `libelf-dev`) and `libcap-dev` are the essential libraries; `llvm-dev` and `binutils-dev` enable the JIT disassembler

## Finding the exact kernel source {.shot}

```text
$ uname -r
6.14.0-1014-oem
```

→ the source package is **linux-oem-6.14** on Launchpad: <https://launchpad.net/ubuntu/+source/linux-oem-6.14>

![](images/c-launchpad-linux-oem-6.14.jpg)

## Downloading and unpacking the source package {.code}

From <https://launchpad.net/ubuntu/+source/linux-oem-6.14/6.14.0-1014.14>:

```sh
BASE=https://launchpad.net/ubuntu/+archive/primary/+sourcefiles/linux-oem-6.14/6.14.0-1014.14
wget $BASE/linux-oem-6.14_6.14.0.orig.tar.gz
wget $BASE/linux-oem-6.14_6.14.0-1014.14.dsc
wget $BASE/linux-oem-6.14_6.14.0-1014.14.diff.gz
dpkg-source -x linux-oem-6.14_6.14.0-1014.14.dsc
```

- `.orig.tar.gz` = upstream sources, `.diff.gz` = Ubuntu patches, `.dsc` = description and checksums
- `dpkg-source -x` verifies the checksums and applies the patches
- Simpler alternative when `deb-src` entries are enabled: `apt-get source linux-image-unsigned-$(uname -r)`

## Building bpftool {.code}

```text
$ cd linux-oem-6.14-6.14.0/
$ ls
arch   certs   CREDITS   debian   debian.oem   drivers  fs   init   ipc   Kconfig   lib
MAINTAINERS  mm  README  samples  security  tools  Ubuntu.md  virt
block  COPYING  crypto  debian.master  Documentation  dropped.txt  include  io_uring  Kbuild
kernel  LICENSES  Makefile  net  rust  scripts  sound  ubuntu  usr
$ cd tools/bpf/bpftool
$ make
$ file bpftool
bpftool: ELF 64-bit LSB pie executable, x86-64, version 1 (SYSV), dynamically linked,
interpreter /lib64/ld-linux-x86-64.so.2, BuildID[sha1]=d81841a1fac8f60651fbfb009d4cdaef7dfcf6dd,
for GNU/Linux 3.2.0, with debug_info, not stripped
```

- `make` builds a private copy of **libbpf** from `tools/lib/bpf` and links it statically into bpftool
- Install it with `sudo make install` (to `/usr/local/sbin`), or use it in place as `./bpftool`

## Checking the binary's dependencies {.xcode}

```text
$ ldd bpftool
    linux-vdso.so.1 (0x000078f5e96f3000)
    libm.so.6 => /lib/x86_64-linux-gnu/libm.so.6 (0x000078f5e1d17000)
    libtinfo.so.6 => /lib/x86_64-linux-gnu/libtinfo.so.6 (0x000078f5e949c000)
    libelf.so.1 => /lib/x86_64-linux-gnu/libelf.so.1 (0x000078f5e95fb000)
    libxml2.so.2 => /lib/x86_64-linux-gnu/libxml2.so.2 (0x000078f5e181e000)
    libz.so.1 => /lib/x86_64-linux-gnu/libz.so.1 (0x000078f5e95df000)
    libstdc++.so.6 => /lib/x86_64-linux-gnu/libstdc++.so.6 (0x000078f5e1400000)
    libcap.so.2 => /lib/x86_64-linux-gnu/libcap.so.2 (0x000078f5e95d2000)
    libLLVM.so.18.1 => /lib/x86_64-linux-gnu/libLLVM.so.18.1 (0x000078f5e1e00000)
    libgcc_s.so.1 => /lib/x86_64-linux-gnu/libgcc_s.so.1 (0x000078f5e946c000)
    libbsd.so.0 => /lib/x86_64-linux-gnu/libbsd.so.0 (0x000078f5e9456000)
    libc.so.6 => /lib/x86_64-linux-gnu/libc.so.6 (0x000078f5e1a00000)
    libicuuc.so.74 => /lib/x86_64-linux-gnu/libicuuc.so.74 (0x000078f5e1000000)
    libzstd.so.1 => /lib/x86_64-linux-gnu/libzstd.so.1 (0x000078f5e9516000)
    /lib64/ld-linux-x86-64.so.2 (0x000078f5e96f5000)
    liblzma.so.5 => /lib/x86_64-linux-gnu/liblzma.so.5 (0x000078f5e9422000)
    libffi.so.8 => /lib/x86_64-linux-gnu/libffi.so.8 (0x000078f5e950a000)
    libmd.so.0 => /lib/x86_64-linux-gnu/libmd.so.0 (0x000078f5e9413000)
    libedit.so.2 => /lib/x86_64-linux-gnu/libedit.so.2 (0x000078f5e94d0000)
    libicudata.so.74 => /lib/x86_64-linux-gnu/libicudata.so.74 (0x000078f5df200000)
```

`libLLVM` is linked because LLVM was found at build time: bpftool then uses it to **disassemble JIT-compiled code** (`prog dump jited`).

## bpftool usage and version {.code}

```text
$ ./bpftool --help
Usage: bpftool [OPTIONS] OBJECT { COMMAND | help }
       bpftool batch file FILE
       bpftool version

       OBJECT := { prog | map | link | cgroup | perf | net | feature | btf | gen | struct_ops | iter }
       OPTIONS := { {-j|--json} [{-p|--pretty}] | {-d|--debug} |
                    {-V|--version} }

$ ./bpftool version
bpftool v7.6.0
using libbpf v1.6
features: llvm, skeletons
```

- `llvm`: JIT disassembly through LLVM (otherwise `libbfd`, or none)
- `skeletons`: `bpftool gen skeleton` is available

## A minimal eBPF program in C

```c
// hello_bpf.c
#include <linux/bpf.h>
#include <bpf/bpf_helpers.h>

SEC("xdp")
int hello_xdp(struct xdp_md *ctx) {
    bpf_printk("Hello eBPF LinuxMaine!\n");
    return XDP_PASS;
}

char _license[] SEC("license") = "GPL";
```

- `SEC("xdp")` places the function in the ELF section `xdp`: the loader knows it is an **XDP** program
- `bpf_printk()` writes to the kernel trace buffer (debugging only: slow, global)
- `XDP_PASS` hands every packet to the normal network stack unchanged
- A **GPL-compatible license** is required to call GPL-only helpers such as `bpf_trace_printk()`
- Clean version in the repository: **`labs/01-hello-xdp`**

## Compiling the BPF object {.code}

```text
$ ls -alh /usr/include/x86_64-linux-gnu/asm/types.h
-rw-r--r-- 1 root root 31 oct. 10 20:20 /usr/include/x86_64-linux-gnu/asm/types.h
$ clang -O2 -target bpf -c hello_bpf.c -o hello_bpf.o -I /usr/include/x86_64-linux-gnu/
$ file hello_bpf.o
hello_bpf.o: ELF 64-bit LSB relocatable, eBPF, version 1 (SYSV), not stripped
```

- With `-target bpf`, Clang does not search the **multiarch** include directory, so `<linux/types.h>` fails on `asm/types.h`: add `-I /usr/include/$(uname -m)-linux-gnu` (or install `gcc-multilib`)
- Add **`-g`** to embed BTF and line information (recommended: better verifier messages and `bpftool prog dump ... linum`)
- `-O2` is required in practice: unoptimized BPF code is usually rejected by the verifier

## Loading: attaching to a network interface {.code}

List the network interfaces:

```text
$ ip -br link | awk '{ print $1 }'
lo
enp0s31f6
wlp0s20f3
docker0
```

Attach the program in section `xdp` of `hello_bpf.o` to `enp0s31f6`, then check:

```text
$ sudo ip link set dev enp0s31f6 xdp obj hello_bpf.o sec xdp
$ sudo ip link show dev enp0s31f6
2: enp0s31f6: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 xdpgeneric qdisc fq_codel state UP mode DEFAULT group default qlen 1000
    link/ether a0:29:19:15:d7:18 brd ff:ff:ff:ff:ff:ff
    prog/xdp id 163 name hello_xdp tag eae079286867639b jited
```

- **`xdpgeneric`**: the e1000e driver of this laptop has no native XDP support, so the kernel fell back to **generic** (skb) mode
- `prog/xdp id 163`: the kernel-wide program ID, used by bpftool

## Checking the attachment {.code}

Network hooks seen by bpftool:

```text
$ sudo bpftool net
xdp:
enp0s31f6(2) generic id 163

tc:

flow_dissector:

netfilter:
```

All loaded eBPF programs:

```text
$ sudo bpftool prog
(...)
163: xdp  name hello_xdp  tag eae079286867639b  gpl
        loaded_at 2025-10-31T20:05:37+0100  uid 0
        xlated 48B  jited 43B  memlock 4096B  map_ids 11
```

- `map_ids 11`: most likely the read-only data map (`.rodata`) holding the format string of `bpf_printk()`
- `xlated` = size after the verifier's rewrites; `jited` = size of the native x86-64 code

## Reading the traces {.xcode}

```text
$ sudo cat /sys/kernel/debug/tracing/trace_pipe
     Web Content-163575  [000] ..s11 84441.883976: bpf_trace_printk: Hello eBPF LinuxMaine!
          <idle>-0       [000] ..s21 84442.021818: bpf_trace_printk: Hello eBPF LinuxMaine!
          <idle>-0       [000] ..s21 84442.722011: bpf_trace_printk: Hello eBPF LinuxMaine!
          <idle>-0       [000] ..s21 84442.903982: bpf_trace_printk: Hello eBPF LinuxMaine!
          <idle>-0       [000] ..s21 84442.928980: bpf_trace_printk: Hello eBPF LinuxMaine!
          <idle>-0       [000] ..s21 84444.156786: bpf_trace_printk: Hello eBPF LinuxMaine!
          <idle>-0       [000] ..s21 84444.157869: bpf_trace_printk: Hello eBPF LinuxMaine!
  URL Classifier-8157    [000] ..s11 84444.229856: bpf_trace_printk: Hello eBPF LinuxMaine!
          <idle>-0       [000] ..s21 84444.235789: bpf_trace_printk: Hello eBPF LinuxMaine!
          <idle>-0       [000] ..s21 84444.237918: bpf_trace_printk: Hello eBPF LinuxMaine!
```

- One line **per received packet**: task interrupted (`Web Content`, `<idle>`), CPU, flags (`s` = softirq), timestamp
- On recent kernels the same file is also at `/sys/kernel/tracing/trace_pipe`; `sudo bpftool prog tracelog` does the same
- Reading `trace_pipe` **consumes** the messages: only one reader at a time

## Unloading the program {.code}

To detach an XDP program from an interface, attach "nothing" with the keyword **`off`**:

```sh
sudo ip link set dev enp0s31f6 xdp off
```

- This removes the XDP program from `enp0s31f6` and restores normal packet processing
- No section or object is needed: `off` is enough
- Check that it is gone:

```sh
sudo ip link show dev enp0s31f6       # no more "xdpgeneric" / "prog/xdp" line
sudo bpftool net                      # empty xdp: section
```

- The program is freed once nothing references it any more (no attachment, no pin, no open file descriptor)

# XIII. iproute2

## iproute2 and BPF loaders {.dense}

- Several interfaces load BPF programs into the kernel: **bcc**, **perf**, **iproute2**, libbpf-based tools, and others
- The kernel source tree provides a user-space library, **`tools/lib/bpf/`** — **libbpf** — first used mostly by perf to load tracing programs; it is generic and now the reference loader
- **bcc** is a toolkit of many useful BPF programs, mostly for tracing, loaded ad hoc through a Python front end that embeds the BPF C code
- **iproute2** manipulates eBPF objects (programs and maps) mainly through the **`ip`** and **`tc`** commands, using **ELF object files** compiled from eBPF-compatible C with Clang. These objects contain the code and map sections to load and attach at the network level (link, filter, action)
- Syntax and semantics of BPF programs differ slightly between these front ends (section names, map definitions)
- The kernel tree also has BPF examples in **`samples/bpf/`** that parse the generated object files and load the code directly through the system call interface

::: credit
Adapted from the Cilium "BPF and XDP Reference Guide" — <https://docs.cilium.io/en/stable/reference-guides/bpf/toolchain/#iproute2>
:::

## Using the `tc` command {.dense}

`tc` (traffic control) attaches an eBPF program as a **classifier** (filter) or an **action**:

```sh
tc qdisc add dev eth0 clsact                                # once: the clsact pseudo-qdisc
tc filter add dev eth0 ingress bpf da obj prog.o sec tc     # attach on ingress
tc filter show dev eth0 ingress                             # check
tc qdisc del dev eth0 clsact                                # remove everything
```

- General form: `tc filter add dev <iface> {ingress|egress|parent <qdisc>} bpf obj <file.o> [sec <section>]`
- `da` (**direct-action**): the program's return code is the verdict (`TC_ACT_OK`, `TC_ACT_SHOT`, …) — the usual mode today
- The ELF **section** selects the program to load (iproute2's historical default: `classifier` for filters, `action` for actions)
- Maps defined in the object are created with the filter; they can be **pinned** in bpffs and shared with other processes
- On kernels ≥ 6.6, **tcx** (multi-program, link-based tc attachment) is the modern alternative, used through libbpf or bpftool

## Using the `ip` command

`ip link` attaches an **XDP** program to a network interface:

```sh
ip link set dev <iface> xdp obj <file.o> sec <section>   # attach (native, else generic)
ip -details link show dev <iface>                       # check
ip link set dev <iface> xdp off                         # detach (rollback)
```

- iproute2 loads, attaches, exports and shares eBPF objects (programs and maps) on network interfaces, mainly with `tc` and `ip`, with advanced map handling and sharing between processes
- The **ELF object files** built in user space are the entry point of all these operations

## Loading XDP object files

Given an object file `prog.o` compiled for XDP, load it on an XDP-capable device `em1`:

```sh
ip link set dev em1 xdp obj prog.o
```

This assumes the program is in iproute2's **default** section, **`prog`** for XDP. If the section has another name, for example `foobar`, name it explicitly:

```sh
ip link set dev em1 xdp obj prog.o sec foobar
```

::: tip
Programs written for libbpf use `SEC("xdp")`: always pass **`sec xdp`** explicitly (as in the hello example) rather than relying on the default section name.
:::

## Loading from the `.text` section {.xcode}

A program can also be loaded from the **`.text`** section. The minimal stand-alone XDP program, with the `__section()` annotation removed from the `xdp_drop` entry point:

```c
#include <linux/bpf.h>

#ifndef __section
# define __section(NAME)                  \
    __attribute__((section(NAME), used))
#endif

int xdp_drop(struct xdp_md *ctx)
{
    return XDP_DROP;
}

char __license[] __section("license") = "GPL";
```

and loaded with: `ip link set dev em1 xdp obj prog.o sec .text`

::: warn
`XDP_DROP` drops **every** incoming packet: never try it on the interface you are connected through.
:::

## Replacing and removing an XDP program {.dense}

By default, `ip` refuses to attach if an XDP program is **already attached**, to prevent accidental replacement. To replace the running program, use **`-force`**:

```sh
ip -force link set dev em1 xdp obj prog.o
```

- Most XDP-capable drivers support **atomic replacement** of the program, with no traffic interruption
- For performance reasons, only **one program** is attached per XDP hook in this mode — no chaining. Programs can be split with **tail calls** to get a similar result (or use libxdp's dispatcher for multiple programs)
- `ip link` shows an `xdp` flag on interfaces with a program attached: `ip link | grep xdp` finds all interfaces running XDP
- `ip -d link` shows more details, including the **BPF program ID**, which can then be inspected with **bpftool**

To remove the existing XDP program from the interface:

```sh
ip link set dev em1 xdp off
```

## XDP operating modes {.xdense .tight}

When a driver switches between non-XDP and **native XDP** mode, it usually has to reconfigure its receive (and transmit) rings so that each packet is linear in a single page that BPF can read and write. After that, replacing the program is an atomic swap.

XDP supports **three operating modes**, all available in iproute2:

| Mode | `ip` keyword | Where the program runs | Notes |
|---|---|---|---|
| **Native** | `xdpdrv` | In the driver's receive path, as early as possible in software | The normal XDP mode; needs driver support — all major 10G/40G+ drivers have it |
| **Generic** | `xdpgeneric` | Later, after the `sk_buff` has been allocated | For drivers without native support and for testing; much slower, rarely used in production |
| **Offload** | `xdpoffload` | **On the NIC** itself (SmartNIC) | Netronome NFP driver; faster than native, but not all helpers are available — the verifier rejects unsupported programs |

- With plain **`xdp`**, the kernel tries **native** first and falls back to **generic** if the driver lacks support
- With **`xdpdrv`**, it tries native **only** and fails otherwise: generic mode is never used by mistake

## Forcing native XDP {.code}

Force native XDP, show the link details, then unload:

```text
# ip -force link set dev em1 xdpdrv obj prog.o
# ip link show
[...]
6: em1: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 xdp qdisc mq state UP mode DORMANT group default qlen 1000
    link/ether be:08:4d:b6:85:65 brd ff:ff:ff:ff:ff:ff
    prog/xdp id 1 tag 57cd311f2e27366b
[...]
# ip link set dev em1 xdpdrv off
```

The `xdp` flag (not `xdpgeneric`) confirms that the program runs in the driver.

## Forcing generic XDP {.code}

Force generic XDP even if the driver supports native XDP, and dump the instructions of the attached program with bpftool:

```text
# ip -force link set dev em1 xdpgeneric obj prog.o
# ip link show
[...]
6: em1: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 xdpgeneric qdisc mq state UP mode DORMANT group default qlen 1000
    link/ether be:08:4d:b6:85:65 brd ff:ff:ff:ff:ff:ff
    prog/xdp id 4 tag 57cd311f2e27366b                <-- BPF program ID 4
[...]
# bpftool prog dump xlated id 4                       <-- dump of the instructions running on em1
   0: (b7) r0 = 1
   1: (95) exit
# ip link set dev em1 xdpgeneric off
```

`r0 = 1` is `XDP_DROP`: this dummy program drops every packet.

::: credit
Adapted from the Cilium "BPF and XDP Reference Guide" — <https://docs.cilium.io/en/stable/reference-guides/bpf/toolchain/#iproute2>
:::

# XIV. libbpf

## libbpf: the C SDK for eBPF

- **libbpf** is the main C library to open, load and manage compiled eBPF programs in the Linux kernel
- It provides high-level and low-level functions for the whole life cycle of an eBPF program:
  - **opening** an ELF object produced by Clang/LLVM
  - **loading** it into the kernel (map creation, CO-RE relocations, verification, JIT)
  - **attaching** programs to hooks
  - **managing maps**
  - **exchanging data** between user space and the kernel (ring buffer, perf buffer)
- Developed in the kernel tree (`tools/lib/bpf/`) and mirrored at <https://github.com/libbpf/libbpf>; current major version **1.x**
- Official documentation: <https://libbpf.readthedocs.io/en/latest/index.html>

![](diagrams/d-libbpf-lifecycle.svg)

## libbpf API at a glance {.dense .tight}

| Function | Role | Example |
|---|---|---|
| `bpf_object__open_file` | Opens an eBPF ELF file (built by Clang/LLVM) | `obj = bpf_object__open_file("prog.bpf.o", NULL);` |
| `bpf_object__load` | Creates the maps and loads the programs into the kernel | `bpf_object__load(obj);` |
| `bpf_program__attach_*` | Attaches a program to a hook (kprobe, tracepoint, …) | `bpf_program__attach_kprobe(prog, false, "do_unlinkat");` |
| `bpf_map__fd` | Returns the file descriptor of a map | `int fd = bpf_map__fd(map);` |
| `bpf_map_update_elem` | Updates a map entry (low-level, FD-based) | `bpf_map_update_elem(fd, &key, &value, BPF_ANY);` |
| `bpf_map_lookup_elem` | Looks up a value in a map (low-level) | `bpf_map_lookup_elem(fd, &key, &value);` |
| `bpf_map_delete_elem` | Deletes a key from a map (low-level) | `bpf_map_delete_elem(fd, &key);` |
| `bpf_object__find_map_by_name` | Finds a map by name | `map = bpf_object__find_map_by_name(obj, "events");` |
| `bpf_object__find_program_by_name` | Finds a program by name in a `bpf_object` | `prog = bpf_object__find_program_by_name(obj, "my_prog");` |
| `bpf_object__prepare` | Prepares the object (relocations, program instructions) without loading — libbpf ≥ 1.6 | `bpf_object__prepare(obj);` |

Sources: libbpf documentation (libbpf.readthedocs.io). Error convention in libbpf 1.x: pointer-returning functions return `NULL` and set `errno`; `int` functions return a **negative error code** (`-errno`).

## Opening a BPF object {.code}

```c
struct bpf_object *bpf_object__open(const char *path);
```

Opens a BPF object from an ELF file. **path**: path of the eBPF ELF file. **Returns** a newly allocated object, or `NULL` on error (`errno` holds the code).

```c
struct bpf_object *obj = bpf_object__open("prog.bpf.o");
if (!obj) { perror("bpf_object__open"); return -1; }
```

```c
struct bpf_object *bpf_object__open_file(const char *path,
                                         const struct bpf_object_open_opts *opts);
```

Same, with advanced options (**opts** may be `NULL`). Options structures carry a size field: always declare them with the **`LIBBPF_OPTS()`** macro.

```c
LIBBPF_OPTS(bpf_object_open_opts, opts, .object_name = "example");
struct bpf_object *obj = bpf_object__open_file("prog.bpf.o", &opts);
if (!obj) { perror("bpf_object__open_file"); return -1; }
```

## Opening from memory {.code}

```c
struct bpf_object *bpf_object__open_mem(const void *obj_buf, size_t obj_buf_sz,
                                        const struct bpf_object_open_opts *opts);
```

- **obj_buf**: pointer to the bytes of the eBPF ELF file, already in memory
- **obj_buf_sz**: total size of the buffer
- **opts**: open options, may be `NULL`
- **Returns** a BPF object, or `NULL` on error

```c
const void *mem_buf = ...;   /* eBPF ELF image already in RAM */
size_t buf_sz = ...;
struct bpf_object *obj = bpf_object__open_mem(mem_buf, buf_sz, NULL);
if (!obj) { perror("bpf_object__open_mem"); return -1; }
```

::: tip
This is what **skeletons** do: `bpftool gen skeleton` embeds the ELF object as a byte array in the generated `.skel.h`, and `<name>__open()` calls `bpf_object__open_mem()` on it — no `.o` file to ship next to the binary.
:::

## Prepare and load {.code}

```c
int bpf_object__prepare(struct bpf_object *obj);   /* libbpf >= 1.6, optional */
```

Prepares the object (relocations, program instructions) **without** loading it — useful to inspect or tune the object first. Returns 0, or a negative error code.

```c
int bpf_object__load(struct bpf_object *obj);
```

Loads the object into the kernel: creates the maps, applies CO-RE relocations, then each program goes through the **verifier** and the **JIT**. Returns 0, or a negative error code.

## Closing an object {.code}

```c
void bpf_object__close(struct bpf_object *obj);
```

Closes the object and frees its memory (maps and programs not pinned or linked are released).

Typical error handling after a failed load:

```c
int err = bpf_object__load(obj);
if (err) {
    fprintf(stderr, "load failed: %s\n", strerror(-err));
    bpf_object__close(obj);
    return -1;
}
```

## Programs: find and get the FD {.code}

```c
struct bpf_program *bpf_object__find_program_by_name(const struct bpf_object *obj,
                                                     const char *name);
```

Finds a program by its **C function name** in the object. Returns the program, or `NULL`.

```c
struct bpf_program *prog = bpf_object__find_program_by_name(obj, "trace_exec");
if (!prog) { fprintf(stderr, "program not found\n"); }
```

```c
int bpf_program__fd(const struct bpf_program *prog);
```

Returns the file descriptor of a **loaded** program, or a negative error code (before `bpf_object__load()` there is no FD yet).

```c
int fd = bpf_program__fd(prog);
if (fd < 0) { fprintf(stderr, "no fd: %s\n", strerror(-fd)); }
```

## Programs: attaching to a kprobe {.xcode .dense}

```c
struct bpf_link *bpf_program__attach_kprobe(const struct bpf_program *prog,
                                            bool retprobe, const char *func_name);
```

- **prog**: program to attach
- **retprobe**: `true` to attach to the function **return** (kretprobe), `false` to its **entry**
- **func_name**: kernel function (symbol) to probe
- **Returns** a `struct bpf_link`, or `NULL` (`errno` set)

```c
struct bpf_link *link = bpf_program__attach_kprobe(prog, false, "do_unlinkat");
if (!link) { perror("attach_kprobe"); }
```

::: warn
Syscall entry points are **architecture-specific symbols**: on x86-64 the function is `__x64_sys_execve`, not `sys_execve`. To trace a syscall portably, use `SEC("ksyscall/execve")` with `bpf_program__attach_ksyscall(prog, "execve", NULL)`, or the `syscalls:sys_enter_execve` tracepoint.
:::

In practice, most tools use `SEC("kprobe/<function>")` and let **`bpf_program__attach()`** or the skeleton's `__attach()` pick the right attach call from the section name.

## Maps: find and get the FD {.code}

```c
struct bpf_map *bpf_object__find_map_by_name(const struct bpf_object *obj,
                                             const char *name);
```

Finds a map by name. Returns the map, or `NULL`.

```c
struct bpf_map *map = bpf_object__find_map_by_name(obj, "event_counts");
if (!map) { fprintf(stderr, "map not found\n"); }
```

```c
int bpf_map__fd(const struct bpf_map *map);
```

Returns the file descriptor of the map (after load), or a negative error code. The FD is what the low-level API (`bpf_map_update_elem()`, `bpf_map_lookup_elem()`, …) and `ring_buffer__new()` take.

```c
int map_fd = bpf_map__fd(map);
if (map_fd < 0) { fprintf(stderr, "map fd: %s\n", strerror(-map_fd)); }
```

## Maps: update, look up, delete {.code .dense}

```c
int bpf_map__update_elem(const struct bpf_map *map, const void *key, size_t key_sz,
                         const void *value, size_t value_sz, __u64 flags);
int bpf_map__lookup_elem(const struct bpf_map *map, const void *key, size_t key_sz,
                         void *value, size_t value_sz, __u64 flags);
int bpf_map__delete_elem(const struct bpf_map *map, const void *key, size_t key_sz,
                         __u64 flags);
```

- **key** / **value**: pointers to the key and the value (for a lookup: the buffer that receives the value)
- **key_sz** / **value_sz**: sizes in bytes — libbpf checks them against the map definition and returns `-EINVAL` on mismatch (for per-CPU maps, `value_sz` is the value size × number of possible CPUs)
- **flags**: update: `BPF_ANY` (create or update), `BPF_NOEXIST` (create only), `BPF_EXIST` (update only); lookup/delete: usually `0` (`BPF_F_LOCK` for spin-locked values)
- **Returns** 0 on success, a negative error code otherwise (`-ENOENT` when the key does not exist)

## Maps: example {.code}

```c
__u32 key = 42;
__u64 value = 123, lookup_val = 0;

int rc = bpf_map__update_elem(map, &key, sizeof(key), &value, sizeof(value), BPF_ANY);
if (rc < 0) fprintf(stderr, "update: %s\n", strerror(-rc));

rc = bpf_map__lookup_elem(map, &key, sizeof(key), &lookup_val, sizeof(lookup_val), 0);
if (rc < 0) fprintf(stderr, "lookup: %s\n", strerror(-rc));

rc = bpf_map__delete_elem(map, &key, sizeof(key), 0);
if (rc < 0) fprintf(stderr, "delete: %s\n", strerror(-rc));
```

- Each family has **variants** for specialized uses (uprobe, tracepoint, XDP, ring buffer, …)
- Always pass the exact sizes, and make sure buffers point to valid **user-space** memory

## struct bpf_object and struct bpf_program {.code}

::: columns
::: column
### `struct bpf_object`

- An eBPF **object loaded in memory**, usually from an ELF file compiled with Clang/LLVM. It groups the programs, maps, global variables and their metadata
- **Usage**: allocate, adjust, load or free a set of eBPF programs
- **Fields**: opaque — only accessed through the API

```c
struct bpf_object *obj =
    bpf_object__open_file("prog.bpf.o", NULL);
bpf_object__load(obj);
/* ... */
bpf_object__close(obj);
```
:::
::: column
### `struct bpf_program`

- **One eBPF program** of an object (instructions, name, ELF section)
- **Accessors**: `bpf_program__name()`, `__section_name()`, `__insns()`, `__insn_cnt()`, `__type()`, `__expected_attach_type()`, `__set_autoload()`
- **Usage**: attach to a hook, get the FD, inspect instructions, pin/unpin

```c
struct bpf_program *prog =
    bpf_object__find_program_by_name(obj,
                                     "event_trace");
int fd = bpf_program__fd(prog);
```
:::
:::

## struct bpf_map and struct bpf_link {.xcode .xdense}

::: columns
::: column
### `struct bpf_map`

- A **table** (hash, array, ring buffer, …) shared by eBPF programs and user space
- **Accessors**: `bpf_map__name()`, `__type()`, `__key_size()`, `__value_size()`, `__max_entries()`, `__fd()`, `__map_flags()`, `__pin_path()`, `__numa_node()`; setters such as `bpf_map__set_max_entries()` work **before load**
- **Usage**: read/write shared data, pin/unpin, reuse an existing map

```c
struct bpf_map *m =
    bpf_object__find_map_by_name(obj,
                                 "global_stats");
int fd = bpf_map__fd(m);
```
:::
::: column
### `struct bpf_link`

- The **attachment** of a program to a kernel hook (kprobe, tracepoint, XDP, …). Destroying the link detaches the program; **pinning** it in bpffs keeps the program attached after the process exits
- **API**: `bpf_link__fd()`, `__pin()`, `__unpin()`, `__detach()`, `__destroy()`

```c
struct bpf_link *link =
    bpf_program__attach_kprobe(prog, false,
                               "do_unlinkat");
/* ... */
bpf_link__destroy(link);
```
:::
:::

## struct bpf_object_open_opts {.dense}

- **Advanced options** used when opening an eBPF object, to tune the loader's behavior
- Always declared with **`LIBBPF_OPTS()`**: the macro zero-fills the structure and sets its `sz` field, which keeps binaries compatible across libbpf versions
- Useful fields (libbpf 1.x):
  - **`object_name`**: custom object name (default: derived from the file name)
  - **`kernel_log_level`**: verifier log level for every program (1 = basic, 2 = verbose, 4 = stats)
  - **`btf_custom_path`**: kernel BTF file to use for CO-RE when the kernel has no `/sys/kernel/btf/vmlinux` (BTFHub)
  - **`pin_root_path`**: directory for maps declared with `LIBBPF_PIN_BY_NAME` (default `/sys/fs/bpf`)
  - **`kconfig`**: values for `extern` Kconfig variables
  - `relaxed_maps`: tolerate unknown fields in legacy map definitions (legacy `bpf_map_def` maps are no longer supported since libbpf 1.0)

## struct bpf_object_open_opts: example {.code}

```c
LIBBPF_OPTS(bpf_object_open_opts, opts,
    .object_name      = "custom_obj",
    .kernel_log_level = 1,                        /* print the verifier log */
    .btf_custom_path  = "/opt/btf/5.4.0-generic.btf",
);
struct bpf_object *obj = bpf_object__open_file("myprog.bpf.o", &opts);
if (!obj) { perror("bpf_object__open_file"); return 1; }
```

- `.object_name` sets the name used when loading the object (visible in `bpftool prog`/`map` output)
- `.kernel_log_level = 1` makes libbpf print the verifier log — the first debugging tool when a load fails
- `.btf_custom_path` lets a CO-RE program run on an older kernel without built-in BTF, using a BTF file extracted for that kernel

## Attach options: kprobe and uprobe {.xcode .xdense}

Advanced configuration for attaching a program to a precise hook. The **BPF cookie** is a 64-bit user value that the program reads with `bpf_get_attach_cookie(ctx)` — one program can then serve many attach points.

::: columns
::: column
### `struct bpf_kprobe_opts`

Fields: `bpf_cookie`, `offset` (offset inside the function), `retprobe`, `attach_mode` (perf event or legacy tracefs).

```c
LIBBPF_OPTS(bpf_kprobe_opts, kopts,
    .retprobe   = true,    /* kretprobe:
                              function return */
    .bpf_cookie = 0x1234,  /* passed to the
                              program */
);
struct bpf_link *link =
    bpf_program__attach_kprobe_opts(prog,
        "do_sys_openat2", &kopts);
```
:::
::: column
### `struct bpf_uprobe_opts`

Fields: `func_name` (resolve a symbol by name), `retprobe`, `bpf_cookie`, `ref_ctr_offset` (USDT semaphore), `attach_mode`. The PID, binary and offset are function arguments.

```c
LIBBPF_OPTS(bpf_uprobe_opts, uopts,
    .func_name = "readline",
    .retprobe  = true,
);
struct bpf_link *link =
    bpf_program__attach_uprobe_opts(prog,
        -1,           /* pid: -1 = all */
        "/bin/bash",  /* binary */
        0,            /* offset (from
                         func_name) */
        &uopts);
```
:::
:::

## Attach options: tracepoint and tc {.xcode .xdense}

::: columns
::: column
### `struct bpf_tracepoint_opts`

Only field: `bpf_cookie`. The category and the event name are function arguments.

```c
LIBBPF_OPTS(bpf_tracepoint_opts, topts,
    .bpf_cookie = 7);
struct bpf_link *link =
    bpf_program__attach_tracepoint_opts(prog,
        "sched",               /* category */
        "sched_process_fork",  /* event */
        &topts);
```

List available tracepoints: `ls /sys/kernel/tracing/events/` (or `bpftrace -l 'tracepoint:sched:*'`).
:::
::: column
### `struct bpf_tc_hook` / `struct bpf_tc_opts`

Attach to **Traffic Control** (classic tc, `clsact` qdisc). Hook fields: `ifindex`, `attach_point` (`BPF_TC_INGRESS`, `BPF_TC_EGRESS`). Opts fields: `prog_fd`, `handle`, `priority`, `flags`.

```c
LIBBPF_OPTS(bpf_tc_hook, hook,
    .ifindex = if_nametoindex("eth0"),
    .attach_point = BPF_TC_INGRESS);
LIBBPF_OPTS(bpf_tc_opts, tc_opts,
    .handle = 1, .priority = 1,
    .prog_fd = bpf_program__fd(prog));

int err = bpf_tc_hook_create(&hook);
if (err && err != -EEXIST)  /* clsact exists */
    return err;
err = bpf_tc_attach(&hook, &tc_opts);
```

To detach: reset `flags`, `prog_fd`, `prog_id` to 0, then `bpf_tc_detach()` and `bpf_tc_hook_destroy()`.
:::
:::

## struct ring_buffer {.xcode .dense}

::: columns
::: column
### `struct ring_buffer` (`BPF_MAP_TYPE_RINGBUF`)

Asynchronous delivery of kernel events to user space. One **C callback** per event, a user context pointer, optional `ring_buffer_opts`.

```c
static int handle_event(void *ctx, void *data,
                        size_t size)
{
    const struct event *e = data;
    printf("pid %d %s\n", e->pid, e->comm);
    return 0;           /* < 0 stops polling */
}

struct ring_buffer *rb = ring_buffer__new(
    bpf_map__fd(skel->maps.events),
    handle_event, NULL /* ctx */, NULL /* opts */);
while (!exiting) {
    int err = ring_buffer__poll(rb, 100 /* ms */);
    if (err == -EINTR) break;
}
ring_buffer__free(rb);
```

**Usage**: event streaming, profiling, high-frequency instrumentation — see `labs/07-libbpf-ringbuf`.
:::
::: column
BPF side, the matching producer:

```c
struct {
    __uint(type, BPF_MAP_TYPE_RINGBUF);
    __uint(max_entries, 256 * 1024);
} events SEC(".maps");

/* in the program */
struct event *e;
e = bpf_ringbuf_reserve(&events,
                        sizeof(*e), 0);
if (!e)
    return 0;      /* buffer full: drop */
e->pid = bpf_get_current_pid_tgid() >> 32;
bpf_get_current_comm(e->comm,
                     sizeof(e->comm));
bpf_ringbuf_submit(e, 0);
```

The ring buffer is shared by all CPUs, keeps event order, and avoids copies: user space reads the memory-mapped buffer directly.
:::
:::

## struct btf {.xcode .dense}

::: columns
::: column
### `struct btf`

The **BPF Type Format**: description and introspection of the kernel types exposed to eBPF.

- Serialized BTF data, mapping between type IDs, sizes, offsets and names
- Accessors: `btf__type_by_id()`, `btf__name_by_offset()`, `btf__find_by_name_kind()`
- **Usage**: the basis of **CO-RE** (Compile Once – Run Everywhere): libbpf relocates field offsets at load time against the running kernel's BTF
- Generate `vmlinux.h` (all kernel types, for BPF programs):

```sh
bpftool btf dump file /sys/kernel/btf/vmlinux \
        format c > vmlinux.h
```
:::
::: column
Look up a kernel type from user space:

```c
struct btf *vmlinux = btf__load_vmlinux_btf();
__s32 id = btf__find_by_name_kind(vmlinux,
               "task_struct", BTF_KIND_STRUCT);
const struct btf_type *t =
    btf__type_by_id(vmlinux, id);
printf("%s: %u bytes\n",
       btf__name_by_offset(vmlinux, t->name_off),
       t->size);
btf__free(vmlinux);
```

Inspect the same type from the shell:

```sh
bpftool btf dump file /sys/kernel/btf/vmlinux \
    | grep -A3 "STRUCT 'task_struct'"
```
:::
:::

## Attach options: syscalls {.xcode .xdense}

::: columns
::: column
### `struct bpf_ksyscall_opts`

Attaches a kprobe to a **syscall handler** by its generic name; libbpf resolves the architecture-specific symbol (`__x64_sys_execve`, `__arm64_sys_execve`, …). Fields: `bpf_cookie`, `retprobe`.

```c
/* BPF side */
SEC("ksyscall/execve")
int BPF_KSYSCALL(handle_execve,
                 const char *filename)
{
    bpf_printk("execve %s", filename);
    return 0;
}
```

```c
/* User space */
LIBBPF_OPTS(bpf_ksyscall_opts, opts,
    .retprobe   = false,
    .bpf_cookie = 42);
struct bpf_link *link =
    bpf_program__attach_ksyscall(prog,
                                 "execve", &opts);
```

**Usage**: trace system calls or detect specific behavior with entry/exit probes.
:::
::: column
Exit probe, to get the return value:

```c
SEC("kretsyscall/execve")
int BPF_KRETPROBE(execve_exit, long ret)
{
    if (ret < 0)
        bpf_printk("execve failed: %ld",
                   ret);
    return 0;
}
```

With a skeleton, `<name>__attach()` attaches `ksyscall/` and `kretsyscall/` programs automatically from their section names.
:::
:::

## Attach options: BPF iterators {.xcode .dense}

::: columns
::: column
### `struct bpf_iter_attach_opts`

**BPF iterators** walk kernel objects (tasks, files, sockets, map elements, …) and print them into a seq_file the user reads. Fields: `link_info` (e.g. restrict to one PID or one map), `link_info_len`. The **target** is set by the section name.

```c
/* BPF side */
SEC("iter/task")
int dump_task(struct bpf_iter__task *ctx)
{
    struct task_struct *t = ctx->task;
    if (t)
        BPF_SEQ_PRINTF(ctx->meta->seq, "%d %s\n",
                       t->pid, t->comm);
    return 0;
}
```

:::
::: column
```c
/* User space */
struct bpf_link *link =
    bpf_program__attach_iter(prog, NULL);
int fd = bpf_iter_create(bpf_link__fd(link));
while ((n = read(fd, buf, sizeof(buf))) > 0)
    write(STDOUT_FILENO, buf, n);
close(fd);
```

**Usage**: list all tasks, dump open files, diagnostics of runtime kernel state.

Without writing a loader:

```sh
bpftool iter pin task.bpf.o /sys/fs/bpf/tasks
cat /sys/fs/bpf/tasks
```
:::
:::

## Netfilter, tcx and netkit attachments {.dense .tight}

Link-based attachments to the **network subsystems** (each returns a `struct bpf_link`):

| Attachment | Kernel | Options and fields | BPF section / return codes |
|---|---|---|---|
| `bpf_program__attach_netfilter(prog, &opts)` | ≥ 6.4 | `pf` (`NFPROTO_IPV4`, `NFPROTO_IPV6`), `hooknum` (`NF_INET_PRE_ROUTING`, `NF_INET_LOCAL_IN`, …), `priority`, `flags` (`BPF_F_NETFILTER_IP_DEFRAG`) | `SEC("netfilter")`, returns `NF_ACCEPT` / `NF_DROP` |
| `bpf_program__attach_tcx(prog, ifindex, &opts)` | ≥ 6.6 | `flags` (`BPF_F_BEFORE`, `BPF_F_AFTER`, `BPF_F_REPLACE`), `relative_fd` / `relative_id`, `expected_revision` | `SEC("tcx/ingress")`, `SEC("tcx/egress")`, returns `TCX_NEXT` / `TCX_PASS` / `TCX_DROP` / `TCX_REDIRECT` |
| `bpf_program__attach_netkit(prog, ifindex, &opts)` | ≥ 6.7 | same as tcx | `SEC("netkit/primary")`, `SEC("netkit/peer")` |

Usages: **Netfilter** — attach programs to packet filtering hooks, for firewalling or custom inspection; **tcx / netkit** — tracing, profiling or dynamic instrumentation in the kernel networking layers, and container datapaths.

## Netfilter and tcx: examples {.code}

::: columns
::: column
```c
/* Netfilter: firewalling or packet inspection */
LIBBPF_OPTS(bpf_netfilter_opts, nf_opts,
    .pf       = NFPROTO_IPV4,
    .hooknum  = NF_INET_LOCAL_IN,
    .priority = -128);
struct bpf_link *l1 =
    bpf_program__attach_netfilter(prog, &nf_opts);
```
:::
::: column
```c
/* tcx: run before the other programs on eth0 ingress */
LIBBPF_OPTS(bpf_tcx_opts, tcx_opts,
    .flags = BPF_F_BEFORE);
struct bpf_link *l2 = bpf_program__attach_tcx(prog,
    if_nametoindex("eth0"), &tcx_opts);
```
:::
:::

```c
/* BPF side */
SEC("netfilter")
int nf_count(struct bpf_nf_ctx *ctx) { /* ... */ return NF_ACCEPT; }

SEC("tcx/ingress")
int tcx_filter(struct __sk_buff *skb) { /* ... */ return TCX_NEXT; }  /* let the next program run */
```

Both links detach automatically when the process exits, unless they are pinned (`bpf_link__pin()`).

## tcx: link-based tc attachment {.dense}

- **tcx** (Linux **6.6**) is the new attachment model for tc BPF programs: programs are attached through **`bpf_link`s** directly on the network device, **without a `clsact` qdisc** — in the original deck, "tc express"
- It aims to reduce the cost of entering BPF programs on the network datapath and to offer a faster, more cache-friendly processing path, which matters for container and Kubernetes datapaths where networking must be as fast as on the host
- Differences from classic tc:
  - **Link-based ownership**: a program stays attached while its link exists, and one application cannot silently replace another's program — tools like Cilium no longer conflict with each other
  - **Multi-program API** (`bpf_mprog`): explicit ordering with `BPF_F_BEFORE` / `BPF_F_AFTER` and a revision counter to avoid races
  - **Fewer indirections**: no qdisc and classifier layer in the fast path
- Related: **netkit** (Linux 6.7) replaces the **veth** pair for containers with a BPF-programmable device pair, giving pods near-host network performance

In short, tcx keeps the flexibility of the tc model while improving latency, efficiency and safety for cloud-native and virtualized networking.

## The kernel network datapath {.dense}

The **kernel network datapath** is the set of mechanisms and structures in the Linux kernel that process network traffic at the lowest level: the path packets (frames) follow from the network interface to the processing, filtering and routing points, and finally to an application.

It includes:

- **Packet reception** by the network interface and its driver (kernel mode) — where **XDP** runs, before any socket buffer (`sk_buff`) is allocated
- **Traversal of the protocol layers** (Ethernet, IP, TCP/UDP, …); each layer reads or adds information
- **Processing hooks**: Netfilter for firewalling, tc/tcx for traffic control, and eBPF attachment points for filtering, inspection or modification
- **Final delivery**: to user space (process, socket) or retransmission on another interface (forwarding)

The datapath is optimized for low latency and efficient resource use: it runs entirely **in kernel space**, without switching to user context. This enables fine-grained network control, statistics collection, QoS policies, and the integration of eBPF for observability or security.

In short, it is the internal Linux "pipeline" every network packet goes through — and the foundation that extensions such as tcx and eBPF build on for advanced processing and monitoring.

## Workflow: open, load, attach {.code}

**Open and load an eBPF object:**

```c
struct bpf_object *obj = bpf_object__open_file("prog.bpf.o", NULL);
if (!obj) return 1;
if (bpf_object__load(obj)) { bpf_object__close(obj); return 1; }
```

This opens the ELF file of the eBPF binary (built with Clang), then creates the maps and loads the programs and global variables.

**Attach a kprobe:**

```c
struct bpf_program *prog = bpf_object__find_program_by_name(obj, "trace_execve");
struct bpf_link *link = bpf_program__attach_kprobe(prog, false, "__x64_sys_execve");
```

Attaches the eBPF program to a kernel hook — here a kprobe on the `execve` syscall handler (x86-64 symbol; prefer `attach_ksyscall` for portability).

## Workflow: the same with a skeleton {.code}

**With a skeleton** (generated by `bpftool gen skeleton prog.bpf.o name prog > prog.skel.h`) the same steps become:

```c
struct prog *skel = prog__open_and_load();
if (!skel || prog__attach(skel)) { prog__destroy(skel); return 1; }
/* ... skel->maps.events, skel->bss->counter, skel->progs.trace_execve ... */
prog__destroy(skel);
```

The generated header embeds the object file, declares typed members for each program, map and global variable section, and wraps open, load, attach and destroy in single calls. Global variables can be set between open and load:

```c
struct prog *skel = prog__open();
skel->rodata->target_pid = 1234;   /* const volatile in the BPF code */
prog__load(skel);
```

## Workflow: maps and advanced concepts {.xdense}

**Using eBPF maps** (low-level, FD-based API from `<bpf/bpf.h>`):

```c
struct bpf_map *events = bpf_object__find_map_by_name(obj, "events");
int fd = bpf_map__fd(events);
bpf_map_update_elem(fd, &key, &value, BPF_ANY);
bpf_map_lookup_elem(fd, &key, &value);
bpf_map_delete_elem(fd, &key);
```

These functions add, read or delete values in an eBPF map shared between the kernel and user space.

**Advanced concepts:**

- **Skeletons**: generated by `bpftool gen skeleton`; they give typed, direct access to programs, maps and global variables (`skel->bss->...`, `skel->rodata->...`)
- **CO-RE / BTF relocations**: libbpf rewrites field offsets and type checks at load time against the running kernel's BTF — one binary runs on many kernel versions
- Modern libbpf also handles **ring buffers**, **tail calls**, global variables, BPF-to-BPF calls and detailed verifier logs: a complete SDK for building advanced Linux tools

::: tip
A complete, buildable example — skeleton, ring buffer, clean shutdown on Ctrl-C — is in the repository: **`labs/07-libbpf-ringbuf`**.
:::

# XV. Debugging

## Developing and debugging eBPF programs {.xdense}

Debugging eBPF programs on Linux relies on a set of tools and methods covering writing, compiling, loading, instrumenting and debugging.

**Main development steps:**

1. **Writing**: eBPF programs are written in a **restricted subset of C**. They must satisfy the constraints of the kernel's eBPF **verifier** (bounded loops, no arbitrary memory access, checked pointers, limited stack, etc.)
2. **Compiling**: Clang with the LLVM BPF back end compiles the code into eBPF bytecode (an ELF `.o` file). It usually needs kernel headers or a `vmlinux.h`, and a suitable Clang/LLVM version:

```sh
clang -O2 -g -target bpf -c my_ebpf_prog.c -o my_ebpf_prog.o
```

3. **Loading and attaching**: the program is loaded into the kernel and attached to a hook (tracepoint, kprobe, XDP, socket, tc/qdisc). Several methods:
   - directly through the **`bpf()` system call** from a user-space program (usually via libbpf)
   - with tools such as **bpftool**, **ip** or **tc** to load and attach the compiled object
   - with Python frameworks such as **BCC** (`from bcc import BPF`) to load programs dynamically and write scripts quickly

`-g` keeps the BTF and debug information: it is required for CO-RE and gives source-annotated verifier logs.

## Tools for development and debugging

- **BCC**: a Python (and C++/Lua) framework to quickly instrument the system with eBPF programs written in C, collect results in user space, attach/detach dynamically and display the output
- **bpftrace**: a tracing language inspired by awk, DTrace and SystemTap (high-level syntax, compiled to bytecode through LLVM) — ideal for quick instrumentation and debugging
- **bpftool**: the eBPF management utility — list, load, attach, detach and **pin** programs and maps in `/sys/fs/bpf`, dump instructions, logs and internal state
- **trace_pipe** and **perf**: debug traces and diagnostics go through `/sys/kernel/tracing/trace_pipe` (also `/sys/kernel/debug/tracing/trace_pipe`) — every `bpf_printk()` ends up there — and `perf` observes execution in real time and collects kernel events

```sh
sudo cat /sys/kernel/tracing/trace_pipe     # bpf_printk() output
sudo bpftool prog tracelog                  # same, through bpftool
```

## Debugging and validation {.dense}

- **Verifier logs**: when a program fails to load, read the log returned by the kernel through the `bpf()` syscall — it shows the instruction, the register state and the limit that was exceeded
  - libbpf prints it on failure; increase the level with `kernel_log_level` in `bpf_object_open_opts`, or install a print callback with `libbpf_set_print()`
  - `bpftool -d prog load prog.o /sys/fs/bpf/p` prints libbpf and verifier debug output
- **Unit testing and simulation**:
  - **`BPF_PROG_TEST_RUN`** (`bpf_prog_test_run_opts()`) runs XDP, tc, socket filter and some tracing programs on a supplied input buffer, without real traffic
  - test in VMs before production (e.g. `virtme-ng` to boot a test kernel in seconds)
  - the kernel tree ships the BPF **selftests** (`make -C tools/testing/selftests/bpf`) and the samples (`make M=samples/bpf`)
- **Observability projects**: Cilium, Falco or Tetragon are built on eBPF and are good advanced examples of debugging at scale

eBPF development on Linux follows a structured cycle: restricted C, compilation with Clang, loading (bpftool, tc, ip, BCC, libbpf), then attachment, instrumentation and debugging with bpftrace, trace_pipe or the verifier logs. BCC, bpftrace, bpftool and perf are the essential tools to build robust and efficient programs quickly.

## bpftool: the introspection tool

**bpftool** is the main introspection and debugging tool for BPF. It is developed and distributed with the Linux kernel tree in `tools/bpf/bpftool/`.

It can dump all BPF programs and maps currently loaded on the system, or list and correlate all maps used by a given program. It can dump all key/value pairs of a map, look up, update and delete individual entries, and get the next key of a key. These operations take BPF program or map IDs, or the path of a program or map **pinned** in the BPF file system. It can also pin maps and programs to the BPF file system.

| Object | Main subcommands |
|---|---|
| `prog` | `show`, `dump xlated`/`jited`, `load`/`loadall`, `attach`/`detach`, `pin`, `tracelog`, `profile`, `run` |
| `map` | `show`, `dump`, `lookup`, `update`, `delete`, `getnext`, `pin`, `create`, `event_pipe` |
| `link`, `btf`, `cgroup`, `net`, `perf`, `iter`, `struct_ops`, `feature`, `gen` | links, BTF dump, cgroup/network attachments, generated skeletons, feature probing |

## bpftool: listing loaded programs {.xcode}

Quick overview of all BPF programs loaded on the host:

```text
$ bpftool prog
398: sched_cls  tag 56207908be8ad877
        loaded_at Apr 09/16:24  uid 0
        xlated 8800B  jited 6184B  memlock 12288B  map_ids 18,5,17,14
399: sched_cls  tag abc95fb4835a6ec9
        loaded_at Apr 09/16:24  uid 0
        xlated 344B  jited 223B  memlock 4096B  map_ids 18
400: sched_cls  tag afd2e542b30ff3ec
        loaded_at Apr 09/16:24  uid 0
        xlated 1720B  jited 1001B  memlock 4096B  map_ids 17
401: sched_cls  tag 2dbbd74ee5d51cc8
        loaded_at Apr 09/16:24  uid 0
        xlated 3728B  jited 2099B  memlock 4096B  map_ids 17
[...]
```

*Example output from a host running Cilium (source: Cilium BPF reference guide).*

## bpftool: listing maps, JSON output {.code}

Likewise, for an overview of all active maps:

```text
$ bpftool map
5: hash  flags 0x0
        key 20B  value 112B  max_entries 65535  memlock 13111296B
6: hash  flags 0x0
        key 20B  value 20B  max_entries 65536  memlock 7344128B
7: hash  flags 0x0
        key 10B  value 16B  max_entries 8192  memlock 790528B
8: hash  flags 0x0
        key 22B  value 28B  max_entries 8192  memlock 987136B
9: hash  flags 0x0
        key 20B  value 8B  max_entries 512000  memlock 49352704B
[...]
```

Every bpftool command also supports **JSON** output with the `--json` option (`-j`); add `--pretty` (`-p`) for readable JSON:

```sh
bpftool prog --json --pretty
bpftool map dump id 5 -p
```

## bpftool: inspecting one program {.xcode .xdense}

To dump the post-verifier BPF instruction image of a given program, start by finding it — for example the program attached to the tc egress hook of `cilium_host`:

```text
$ tc filter show dev cilium_host egress
filter protocol all pref 1 bpf chain 0
filter protocol all pref 1 bpf chain 0 handle 0x1 bpf_host.o:[from-netdev] \
                    direct-action not_in_hw id 406 tag e0362f5bd9163a0a jited
```

The program from object file `bpf_host.o`, section `from-netdev`, has BPF program ID **406** (`id 406`). With this ID, bpftool gives high-level metadata about the program:

```text
$ bpftool prog show id 406
406: sched_cls  tag e0362f5bd9163a0a
     loaded_at Apr 09/16:24  uid 0
     xlated 11144B  jited 7721B  memlock 12288B  map_ids 18,20,8,5,6,14
```

- Type **`sched_cls`** (`BPF_PROG_TYPE_SCHED_CLS`); **tag** `e0362f5bd9163a0a` (a SHA over the instruction sequence)
- Loaded by **`uid 0`** (root) on **Apr 09 at 16:24**
- The BPF instruction sequence is **11,144 bytes** long and the JIT image **7,721 bytes**
- The program itself (maps excluded) uses **12,288 bytes**, charged to `uid 0`
- It uses the BPF maps with IDs **18, 20, 8, 5, 6 and 14** — IDs that can be used to inspect or dump the maps themselves

## bpftool: dumping translated instructions {.code}

bpftool can also dump the BPF instructions the program actually runs (**xlated**, i.e. after the verifier's rewrites):

```text
$ bpftool prog dump xlated id 406
 0: (b7) r7 = 0
 1: (63) *(u32 *)(r1 +60) = r7
 2: (63) *(u32 *)(r1 +56) = r7
 3: (63) *(u32 *)(r1 +52) = r7
[...]
47: (bf) r4 = r10
48: (07) r4 += -40
49: (79) r6 = *(u64 *)(r10 -104)
50: (bf) r1 = r6
51: (18) r2 = map[id:18]                    <-- BPF map id 18
53: (b7) r5 = 32
54: (85) call bpf_skb_event_output#5656112  <-- BPF helper call
55: (69) r1 = *(u16 *)(r6 +192)
[...]
```

bpftool correlates **map IDs** in the instruction stream, as well as calls to **BPF helpers** or to other BPF programs.

With a program compiled with `-g` (BTF line info), add **`linum`** to see the C source line of each instruction: `bpftool prog dump xlated id 406 linum`.

## bpftool: dumping the JIT image {.code}

The instruction dump reuses the same printer as the kernel's BPF verifier. Since the program was **JIT-compiled**, the native image generated from the xlated instructions above is what actually runs — and bpftool can dump it too:

```text
$ bpftool prog dump jited id 406
 0:   push   %rbp
 1:   mov    %rsp,%rbp
 4:   sub    $0x228,%rsp
 b:   sub    $0x28,%rbp
 f:   mov    %rbx,0x0(%rbp)
13:   mov    %r13,0x8(%rbp)
17:   mov    %r14,0x10(%rbp)
1b:   mov    %r15,0x18(%rbp)
1f:   xor    %eax,%eax
21:   mov    %rax,0x20(%rbp)
25:   mov    0x80(%rdi),%r9d
[...]
```

Disassembling the JIT image requires bpftool built with **libbfd** or **LLVM** disassembler support (`bpftool version` lists the features).

## bpftool: interleaving opcodes {.xcode}

::: columns
::: column
Mainly for **BPF JIT developers**: interleave the disassembly with the actual native opcodes:

```text
$ bpftool prog dump jited id 406 opcodes
 0:   push   %rbp
       55
 1:   mov    %rsp,%rbp
       48 89 e5
 4:   sub    $0x228,%rsp
       48 81 ec 28 02 00 00
 b:   sub    $0x28,%rbp
       48 83 ed 28
 f:   mov    %rbx,0x0(%rbp)
       48 89 5d 00
13:   mov    %r13,0x8(%rbp)
       4c 89 6d 08
17:   mov    %r14,0x10(%rbp)
       4c 89 75 10
1b:   mov    %r15,0x18(%rbp)
       4c 89 7d 18
[...]
```
:::
::: column
The same interleaving works for regular BPF instructions, which is sometimes useful for debugging in the kernel:

```text
$ bpftool prog dump xlated id 406 opcodes
 0: (b7) r7 = 0
    b7 07 00 00 00 00 00 00
 1: (63) *(u32 *)(r1 +60) = r7
    63 71 3c 00 00 00 00 00
 2: (63) *(u32 *)(r1 +56) = r7
    63 71 38 00 00 00 00 00
 3: (63) *(u32 *)(r1 +52) = r7
    63 71 34 00 00 00 00 00
 4: (63) *(u32 *)(r1 +48) = r7
    63 71 30 00 00 00 00 00
 5: (63) *(u32 *)(r1 +64) = r7
    63 71 40 00 00 00 00 00
[...]
```
:::
:::

## bpftool: control-flow graph with Graphviz {.dense}

::: columns
::: {.column width="62%"}
The **basic blocks** of a program can be visualized with Graphviz: bpftool's **`visual`** dump mode generates a `.dot` file instead of the plain xlated listing, which can then be converted to PNG or SVG:

```sh
bpftool prog dump xlated id 406 visual &> output.dot
dot -Tpng output.dot -o output.png
```

Alternatively, open the dot file in an interactive viewer such as **dotty** or **xdot**:

```sh
dotty output.dot
```

The figure shows a small excerpt of the result for `bpf_host.o`.

The **xlated** dump shows the instructions **after verification**, i.e. as the BPF interpreter would run them. In the kernel, the verifier performs various **rewrites** of the original instructions supplied by the BPF loader.
:::
::: {.column width="34%"}
![](images/d-bpftool-visual-dotty.jpg)
:::
:::

## bpftool: verifier rewrites {.code}

One example of rewrite is **inlining helper functions** to improve run-time performance — here for a hash table lookup:

```text
$ bpftool prog dump xlated id 3
 0: (b7) r1 = 2
 1: (63) *(u32 *)(r10 -4) = r1
 2: (bf) r2 = r10
 3: (07) r2 += -4
 4: (18) r1 = map[id:2]                      <-- BPF map id 2
 6: (85) call __htab_map_lookup_elem#77408   <-+ BPF helper inlined rewrite
 7: (15) if r0 == 0x0 goto pc+2                |
 8: (07) r0 += 56                              |
 9: (79) r0 = *(u64 *)(r0 +0)                <-+
10: (15) if r0 == 0x0 goto pc+24
11: (bf) r2 = r10
12: (07) r2 += -4
[...]
```

The program called `bpf_map_lookup_elem()`; the verifier replaced the generic helper call with a direct call to the hash map's internal lookup function plus the inlined value-pointer computation.

## bpftool: symbol resolution through kallsyms {.dense}

- bpftool resolves calls to **helper functions** and **BPF-to-BPF calls** through **kallsyms**
- So make sure that JIT-compiled BPF programs are exposed in kallsyms (`bpf_jit_kallsyms`) and that kallsyms addresses are **not obfuscated**; otherwise calls are shown as `call bpf_unspec#0`:

```sh
sudo sysctl -w kernel.kptr_restrict=0       # echo 0 > /proc/sys/kernel/kptr_restrict
sudo sysctl -w net.core.bpf_jit_kallsyms=1  # echo 1 > /proc/sys/net/core/bpf_jit_kallsyms
```

- BPF-to-BPF calls are correlated for both the **interpreter** and the **JIT**. With the JIT, the label of the subprogram is shown as the call target
- In both cases, **`pc+2`** is the offset relative to the program counter (pc) of the call target, which designates the subprogram

::: warn
`kptr_restrict=0` exposes kernel addresses to unprivileged users (KASLR bypass helper): use it on a **test machine** only, and restore the previous value afterwards.
:::

Sources:

- <https://docs.cilium.io/en/stable/reference-guides/bpf/debug_and_test/#bpftool>
- <https://docs.cilium.io/en/stable/reference-guides/bpf/debug_and_test/#miscellaneous>
- <https://docs.cilium.io/en/stable/reference-guides/bpf/debug_and_test/#tracing-pipe>

# XVI. Tools: Kyanos

## Kyanos: per-request network latency with eBPF

Your production is slow, but where is the time going — in the socket, the network, the process?

**Kyanos** is an eBPF-based tool that **timestamps every step** of a request:

- captures **HTTP, Redis, MySQL, DNS, …** requests and responses
- shows **who talks to whom**, how long each exchange takes, and where it stalls
- sorts and aggregates by **latency, size, protocol, container, PID**, …

No need for tcpdump or Wireshark:

- **one single binary**
- **no dependencies**
- everything is displayed **directly in the terminal**

Releases: <https://github.com/hengyoush/kyanos/releases>

## Kyanos architecture {.image}

![](images/d-kyanos-architecture.jpg)

::: credit
Source: Kyanos documentation — <https://kyanos.io/how-to-add-a-new-protocol>
:::

## Kyanos: TLS and kernel timing

- Kyanos can **decrypt SSL/TLS** traffic, by hooking the TLS library (OpenSSL) in user space before encryption and after decryption
- It shows the **time spent in each kernel step** of a request — from the send call down to the NIC, and back up to the response: everything is traced
- Example — the slowest requests of the last 5 seconds:

```sh
kyanos stat --slow --time 5
```

You now know what is hurting your performance.

GitHub: <https://github.com/hengyoush/kyanos>

## Kyanos: building from source {.xcode .xdense}

Besides the toolchain versions listed in the project documentation, the build environment needs the following packages:

```sh
sudo apt install linux-tools-common linux-tools-generic pkgconf libelf-dev
```

On Ubuntu 20.04 or later, the build environment can be initialized with a single command:

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/hengyoush/kyanos/refs/heads/main/init_env.sh)"
```

Then:

```sh
git clone https://github.com/hengyoush/kyanos && cd kyanos
git submodule update --init --recursive
make build-bpf && make
# or, to embed BTF for kernels without /sys/kernel/btf/vmlinux:
make build-bpf && make btfgen BUILD_ARCH=x86_64 ARCH_BPF_NAME=x86 && make    # x86_64
make build-bpf && make btfgen BUILD_ARCH=arm64 ARCH_BPF_NAME=arm64 && make   # arm64
```

::: warn
`curl … | bash` runs a remote script as you: read it first. Prebuilt binaries are available on the releases page.
:::

## Kyanos in action {.image}

![](images/d-kyanos-stat-slow-demo.jpg)

::: credit
Frame from the Kyanos demo — <https://github.com/hengyoush/kyanos/raw/main/docs/public/kyanos-demo.gif>
:::

## Kyanos: watching all traffic {.shot}

The simplest usage, `sudo ./kyanos watch`, captures **every protocol** Kyanos currently supports:

![](images/d-kyanos-watch.jpg)

Each request–response record is a row of the table; each column holds basic information about the request. Navigate between records with the **arrow keys** or **j/k**.

## Kyanos: HTTP traffic with latency {.shot}

Capture **HTTP** traffic and display the latency with `sudo ./kyanos watch http` — or a single path with `sudo ./kyanos watch http --path /abc`:

![](images/d-kyanos-watch-http.jpg)

## Kyanos: Redis traffic and slowest requests {.shot}

::: columns
::: column
Capture **Redis** traffic with latency:

```sh
sudo ./kyanos watch redis
```

![](images/d-kyanos-watch-redis.jpg)
:::
::: column
Show the **slowest requests** of the last 5 seconds:

```sh
sudo ./kyanos stat --slow --time 5
```

The result is the aggregated table shown on the "Kyanos in action" slide; press **Enter** on a row for the details.
:::
:::

## Kyanos: request details {.shot}

Press **Enter** on a record to display its details:

![](images/d-kyanos-record-detail.jpg)

First part: time spent in each step (process, socket, NIC); second part: connection metadata; third part: the request and response contents.

# XVII. Glossary

## Glossary (1/3) {.dense .tight}

| Term | Definition |
|---|---|
| **eBPF** (extended Berkeley Packet Filter) | Technology that safely runs small programs in the Linux kernel, without changing kernel source code or loading modules. Used to add run-time features to the kernel |
| **eBPF program** | Small piece of code compiled to BPF bytecode and run by the in-kernel virtual machine (or JIT-compiled), usually attached to triggers such as system calls, network events or tracers |
| **eBPF verifier** | Kernel component that statically analyzes programs before loading them to guarantee safety and termination, and to prevent any behavior that could crash or hang the kernel |
| **JIT (Just-In-Time) compiler** | Kernel compiler that translates eBPF bytecode into native machine code for faster execution |
| **eBPF hooks** | Attachment points in the kernel — kprobes (kernel instrumentation), uprobes (user space), tracepoints, sockets, networking — where eBPF programs run when events occur |
| **bpftrace** | High-level tracing language based on eBPF, with awk/C-inspired scripts to analyze and trace the system in real time |
| **libbpf** | User-space library to load, manage and interact with eBPF programs |

## Glossary (2/3) {.dense .tight}

| Term | Definition |
|---|---|
| **eBPF maps** | Key/value data structures used to store and share data between eBPF programs, or between the kernel and user space |
| **XDP** (eXpress Data Path) | eBPF hook for very fast packet processing directly in the network driver, before the kernel network stack — high-performance filtering or redirection |
| **seccomp-bpf** | System call filtering mechanism that restricts what a process may do, to strengthen security. It uses **classic BPF** (cBPF) filters, not eBPF |
| **BTF** (BPF Type Format) | Compact type metadata of the kernel (and of BPF programs) that lets eBPF programs understand kernel structures; the basis of CO-RE portability |
| **bpftool** | Linux kernel user-space tool to inspect and manipulate eBPF programs, maps and links from the command line |
| **AF_XDP** | Socket family optimized for high-performance packet I/O, fed by an XDP program that redirects packets to user space |
| **Tracepoint** | Static trace point in the Linux kernel, usable as an eBPF attachment point to collect data |
| **kprobe** | Dynamic tracing method that runs an eBPF program when given kernel functions are called (kretprobe: on return) |

## Glossary (3/3) {.dense .tight}

| Term | Definition |
|---|---|
| **uprobe** | User-space tracing method, similar to kprobe but for functions in user-space applications and libraries (uretprobe: on return) |
| **BCC** (BPF Compiler Collection) | Set of tools and libraries that make it easier to write eBPF programs, often used from Python |
| **bpfilter** | Project to replace parts of iptables by translating rules into eBPF programs. The in-kernel prototype was **removed** from mainline Linux in 2024; work continues out of tree |
| **eBPF sandbox** | The safe, restricted execution environment in the kernel that prevents eBPF programs from affecting system stability |
| **Observability** | The ability to measure the internal behavior of the system in real time — with eBPF, for monitoring, debugging and security |
| **LLVM** | Compiler infrastructure whose BPF back end (through Clang) compiles high-level languages into eBPF bytecode; GCC also has a BPF back end since GCC 13 |
| **CO-RE** (Compile Once – Run Everywhere) | libbpf mechanism that relocates field accesses at load time using BTF, so one compiled program runs on many kernel versions |

# XVIII. Further Reading

## Linux events and BPF support {.image}

![](images/d-gregg-linux-events-bpf-support.jpg)

::: credit
Brendan Gregg — <https://www.brendangregg.com/ebpf.html>
:::

## Linux bcc/BPF tracing tools {.image}

![](images/d-gregg-bcc-tracing-tools.jpg)

::: credit
Brendan Gregg — <https://github.com/iovisor/bcc#tools>
:::

## Event tracing efficiency {.image}

![](images/d-gregg-event-tracing-efficiency.jpg)

::: credit
Brendan Gregg — BPF tracing presentations (brendangregg.com)
:::

## BPF tracing internals {.image}

![](images/d-gregg-bpf-tracing-internals.jpg)

::: credit
Brendan Gregg — BPF tracing presentations (brendangregg.com)
:::

## Linux sandboxing tools {.image}

![](images/d-linux-sandboxing-tools.jpg)

::: credit
Dan Nanni — study-notes.org
:::

## Links: reference documentation {.xdense}

- **Linux kernel documentation**: `Documentation/bpf/` in the kernel source tree, online at <https://docs.kernel.org/bpf/>
- **Instruction set specification** (RFC 9669): <https://docs.kernel.org/bpf/standardization/instruction-set.html>
- **BPF Design Q&A** — FAQ for kernel-related eBPF questions: <https://docs.kernel.org/bpf/bpf_design_QA.html>
- **eBPF Docs** — the technical documentation for eBPF: <https://docs.ebpf.io/>
- **BPF and XDP Reference Guide** — Cilium documentation: <https://docs.cilium.io/en/stable/reference-guides/bpf/>
- **libbpf** and **bpftool**: <https://github.com/libbpf/libbpf>, <https://github.com/libbpf/bpftool>
- **BCC**: <https://github.com/iovisor/bcc> — **bpftrace**: <https://github.com/bpftrace/bpftrace> (formerly under iovisor)
- **Kernel selftests**: `tools/testing/selftests/bpf/` — <https://elixir.bootlin.com/linux/latest/source/tools/testing/selftests/bpf/>
- **Bootlin** "Debugging, Tracing, and Profiling" training: <https://bootlin.com/training/debugging/>
- **Learning eBPF**, Liz Rice (free PDF from Isovalent): <https://cilium.isovalent.com/hubfs/Learning-eBPF%20-%20Full%20book.pdf>
- Brendan Gregg, *Linux perf analysis with eBPF* (SCALE 2017): <https://www.brendangregg.com/Slides/SCALE2017_perf_analysis_eBPF/>
- Quarkslab, *Defeating eBPF uprobe monitoring*: <https://blog.quarkslab.com/defeating-ebpf-uprobe-monitoring.html>

## Links: tutorials and books {.dense}

::: columns
::: column
### Tutorials

- *Learn eBPF Tracing: Tutorial and Examples* — Brendan Gregg's blog, Jan 2019: <https://www.brendangregg.com/blog/2019-01-01/learn-ebpf-tracing.html>
- *XDP Hands-On Tutorial* — xdp-project, 2019: <https://github.com/xdp-project/xdp-tutorial>
- *BCC, libbpf and BPF CO-RE tutorials* — Andrii Nakryiko (Facebook BPF blog), 2020: <https://nakryiko.com/>
- *eBPF Tutorial: Learning eBPF Step by Step with Examples* — eunomia-bpf, 2024: <https://github.com/eunomia-bpf/bpf-developer-tutorial>
:::
::: column
### Books

- *Learning eBPF*, Liz Rice, O'Reilly, 2023
- *Security Observability with eBPF*, Natália Réka Ivánkó and Jed Salazar, O'Reilly, 2022
- *What is eBPF?*, Liz Rice, O'Reilly, 2022
- *Systems Performance: Enterprise and the Cloud*, 2nd edition, Brendan Gregg, Addison-Wesley, 2020
- *BPF Performance Tools*, Brendan Gregg, Addison-Wesley, Dec 2019
- *Linux Observability with BPF*, David Calavera and Lorenzo Fontana, O'Reilly, Nov 2019
:::
:::

## Links: talks {.dense}

::: columns
::: column
### General

- *eBPF and Kubernetes: Little Helper Minions for Scaling Microservices* — Daniel Borkmann, KubeCon EU, Aug 2020
- *eBPF – Rethinking the Linux Kernel* — Thomas Graf, QCon London, Apr 2020
- *BPF as a revolutionary technology for the container landscape* — Daniel Borkmann, FOSDEM, Feb 2020
- *BPF at Facebook* — Alexei Starovoitov, Performance Summit, Dec 2019
- *BPF: A New Type of Software* — Brendan Gregg, Ubuntu Masters, Oct 2019
- *The ubiquity but also the necessity of eBPF as a technology* — David S. Miller, Kernel Recipes, Oct 2019

### Deep dives

- *BPF and Spectre: Mitigating transient execution attacks* — Daniel Borkmann, eBPF Summit, Aug 2021
- *BPF Internals* — Brendan Gregg, USENIX LISA, Jun 2021
:::
:::

## Links: Cilium and Hubble talks {.xdense}

::: columns
::: column
### Cilium and Hubble

- Cilium Slack: <https://cilium.slack.com>
- *Advanced BPF Kernel Features for the Container Age* — Daniel Borkmann, FOSDEM, Feb 2021
- *Kubernetes Service Load-Balancing at Scale with BPF & XDP* — Daniel Borkmann & Martynas Pumputis, Linux Plumbers, Aug 2020
- *Hubble – eBPF Based Observability for Kubernetes* — Sebastian Wicki, KubeCon EU, Aug 2020
- *Liberating Kubernetes from kube-proxy and iptables* — Martynas Pumputis, KubeCon US 2019
- *Understanding and Troubleshooting the eBPF Datapath in Cilium* — Nathan Sweet, KubeCon US 2019
- *Transparent Chaos Testing with Envoy, Cilium and BPF* — Thomas Graf, KubeCon EU 2019
:::
::: column
- *Cilium – Bringing the BPF Revolution to Kubernetes Networking and Security* — Thomas Graf, All Systems Go!, Berlin, Sep 2018
- *How to Make Linux Microservice-Aware with eBPF* — Thomas Graf, QCon San Francisco, 2018
- *Accelerating Envoy with the Linux Kernel* — Thomas Graf, KubeCon EU 2018
- *Cilium – Network and Application Security with BPF and XDP* — Thomas Graf, DockerCon Austin, Apr 2017
:::
:::

## Links: articles and blogs

- *BPF for security — and chaos — in Kubernetes* — Sean Kerner, LWN, Jun 2019
- *Linux Technology for the New Year: eBPF* — Joab Jackson, The New Stack, Dec 2018
- *A thorough introduction to eBPF* — Matt Fleming, LWN, Dec 2017: <https://lwn.net/Articles/740157/>
- *Cilium, BPF and XDP* — Google Open Source Blog, Nov 2016
- Archive of BPF articles — LWN, since Apr 2011: <https://lwn.net/Kernel/Index/#Berkeley_Packet_Filter>
- BPF articles by Cloudflare, since March 2018: <https://blog.cloudflare.com/tag/ebpf/>
- BPF articles by Facebook/Meta engineers, since August 2018

Most of these references come from the "Infrastructure" and "Resources" pages of <https://ebpf.io/>.

## License

This work is licensed under a **Creative Commons Attribution-ShareAlike 3.0 Unported License** (CC BY-SA 3.0): <https://creativecommons.org/licenses/by-sa/3.0/>.

It makes use of the works of **Mateus Machado Luna**.

Third-party figures (Brendan Gregg, Kyanos, Cilium documentation, Dan Nanni, and others) remain the property of their authors and are credited on each slide.

## Questions? {.shot}

::: center
**Questions?**

Thierry GAYET — LinuX Maine association — <https://linuxmaine.org/>
:::
