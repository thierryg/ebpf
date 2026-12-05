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

## Agenda {.xdense}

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
17. **Development Toolchains and Libraries** — C, Go, Rust, CO-RE, BTF
:::
::: column
18. **Kernel Reference** — syscall, program types, maps, helpers, kfuncs, limits, versions
19. **The Networking Ecosystem** — XDP, AF_XDP, tc, Cilium, load balancers, packet tracing
20. **Observability, Tracing and Profiling** — tool catalogs, profilers, APM
21. **Security** — runtime protection and hardening
22. **Kernel Extensibility, Testing and Operations** — sched_ext, struct_ops, CI, production
23. **Glossary** — A to Z
24. **Further Reading** — diagrams and links
25. **Bibliography** — papers, specifications, books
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

## Labs in this repository: an eBPF SDK {.xdense .tight}

The `labs/` directory is an **eBPF examples SDK**: ~100 examples organized **by theme**, spanning every toolchain (libbpf CO-RE, eunomia-bpf, BCC, bpftrace, Go, Rust). See `labs/README.md` (catalog) and `labs/GETTING-STARTED.md`.

| Theme | Covers |
|---|---|
| `labs/00-getting-started` | First programs in each toolchain |
| `labs/tracing` | kprobes, uprobes, tracepoints, fentry, snoop tools |
| `labs/networking` | XDP, tc, sockops, packet capture, load balancing |
| `labs/security` | BPF LSM, access control, TLS inspection, detection |
| `labs/profiling` | runqlat, profile, memleak, biopattern, funclatency |
| `labs/scheduling` | sched_ext (scx) schedulers |
| `labs/maps-and-data` | ring buffer, user ring buffer, bootstrap, BTF |
| `labs/advanced` | kfuncs, HID-BPF, GPU, energy, Go/Rust/userspace, tools |
| `labs/bpftrace` | bpftrace scripts and one-liners |

Examples marked **★** in the catalog are curated and **build-tested** here: `make -C labs`. Upstream examples keep their original build files and licenses; build each with the toolchain named in its README. Loading programs requires root (or `CAP_BPF` + `CAP_PERFMON`/`CAP_NET_ADMIN`).

The walkthrough examples in the rest of this section come from the upstream **bpf-developer-tutorial** by eunomia-bpf: <https://github.com/eunomia-bpf/bpf-developer-tutorial> (MIT license), also included in `labs/`.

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

# XVII. Development Toolchains and Libraries

## The eBPF toolchain landscape {.image}

![](diagrams/e-toolchain-landscape.svg)

::: credit
Every path ends with the same artifact: a BPF ELF object (or bytecode generated at run time) loaded through the `bpf()` system call.
:::

## Three ways to ship an eBPF program {.xdense}

| Model | Compile when? | Where? | Examples | Runtime needs on the target |
|---|---|---|---|---|
| **Run-time compilation** | Every start | On the target | BCC (Python, C++, Lua) | clang/LLVM libraries, kernel headers, ~100 MB of dependencies, CPU time at startup |
| **Scripted, embedded compiler** | Every start | On the target | bpftrace, ply | bpftrace: LLVM linked in; ply: its own small compiler, no LLVM |
| **Compile once, run everywhere (CO-RE)** | Once, in CI | Build host | libbpf (C), cilium/ebpf (Go), libbpfgo, aya and libbpf-rs (Rust), eunomia-bpf | Kernel BTF only (`/sys/kernel/btf/vmlinux`, or a BTF file shipped with the app) |

- The industry has largely moved to **CO-RE**: small static binaries, no compiler on production hosts, deterministic startup
- BCC and bpftrace remain the best tools for **interactive** exploration (sections X and XI); BCC's own `libbpf-tools/` directory is the CO-RE rewrite of its classic tools

::: tip
Rule of thumb: prototype with bpftrace, ship with a CO-RE library in the language of the rest of your product.
:::

## clang/LLVM: the reference BPF compiler {.xdense .code}

::: columns
::: column
- **What**: the LLVM `BPF` back end, upstream since LLVM 3.7 (2015); the compiler used by the kernel selftests, libbpf, Cilium, Falco, Tracee, …
- **License**: Apache-2.0 with LLVM exception — <https://llvm.org>
- **Install**: `apt install clang llvm` / `dnf install clang llvm`
- **Targets** (`llc --version`):
  - `bpf` — host endianness
  - `bpfel` — little endian (x86-64, arm64, …)
  - `bpfeb` — big endian (s390x, …)
- **Always** compile with `-O2`: unoptimized code is usually rejected by the verifier (stack usage, unbounded patterns)
- **Always** add `-g`: it produces the `.BTF` and `.BTF.ext` sections needed by CO-RE, `bpftool prog dump … linum` and the verifier log source annotations
:::
::: column
```sh
clang -g -O2 --target=bpf -mcpu=v3 \
      -D__TARGET_ARCH_x86 \
      -I. -I/usr/include/$(uname -m)-linux-gnu \
      -c prog.bpf.c -o prog.bpf.o
```

| `-mcpu` | Adds | Kernel |
|---|---|---|
| `v1` | Base eBPF ISA | 3.18+ |
| `v2` | `JLT`/`JLE`/`JSLT`/`JSLE` jumps | 4.14+ |
| `v3` | 32-bit jumps (`JMP32`), ALU32 code | 5.1+ |
| `v4` | Sign-extending loads/moves, `bswap`, signed `div`/`mod`, `gotol` (LLVM 17+) | 6.6+ |
| `probe` | Asks the build host's kernel | — |

`generic` is an alias of `v1`. Defaults changed across LLVM releases: **set `-mcpu` explicitly**.
:::
:::

## clang/LLVM: inspecting objects {.xcode .xdense}

::: columns
::: column
```sh
# Sections: one per program (SEC name), plus maps,
# global data, license, BTF and CO-RE relocations
llvm-readelf -S prog.bpf.o
#  [ 3] tp/syscalls/sys_enter_execve PROGBITS ...
#  [ 6] .rodata    PROGBITS ...
#  [16] .BTF       PROGBITS ...
#  [18] .BTF.ext   PROGBITS ...

# Disassemble, interleaved with C source (needs -g)
llvm-objdump -d -S --no-show-raw-insn prog.bpf.o

# Symbols: programs, maps, global variables
llvm-objdump -t prog.bpf.o

# Emit BPF assembly instead of an object
clang -O2 -g --target=bpf -S prog.bpf.c -o prog.s
```
:::
::: column
**Stripping safely**

```sh
llvm-strip -g prog.bpf.o     # drops DWARF only
```

- `-g` (`--strip-debug`) removes the `.debug_*` DWARF sections but **keeps `.BTF` and `.BTF.ext`**: verified here, a 4.3 KB object became 2.1 KB with all four BTF sections intact
- libbpf-bootstrap strips every object this way before `bpftool gen skeleton`, which embeds the object in the generated header
- **Never** run plain `strip` or `--strip-all` on a BPF object: the symbol table (program and map names) is lost and libbpf cannot load it

::: tip
`-fno-asynchronous-unwind-tables`, `-Wall` and `-Werror` are harmless extras; `-fstack-protector` must stay off (it is off by default for the BPF target).
:::
:::
:::

## GCC BPF back end {.xdense .code}

::: columns
::: column
- **What**: GCC's BPF target (`bpf-unknown-none`), mainly by Oracle; merged in GCC 10, **usable for real programs from GCC 13**
- **License**: GPL-3.0 with the GCC runtime library exception — <https://gcc.gnu.org/onlinedocs/gcc/eBPF-Options.html>
- **Install**: Debian/Ubuntu package `gcc-bpf` (binary `bpf-gcc` or `bpf-unknown-none-gcc`, depending on packaging)
- **Status**:
  - BTF and CO-RE (`-mco-re`, `preserve_access_index`) implemented, on by default in recent releases
  - Kernel selftests have a GCC flavor (`BPF_GCC` in the selftests Makefile)
  - Gaps vs. clang: no `#pragma clang attribute push` (used by `vmlinux.h`); some newer attributes and atomics lag
:::
::: column
```sh
bpf-gcc -O2 -g -mcpu=v3 -mco-re \
        -D__TARGET_ARCH_x86 -I. \
        -c prog.bpf.c -o prog.bpf.o
```

**Why a second compiler matters**

- Distributions that build everything with GCC (and kernels built with GCC) can build BPF programs without LLVM
- Two independent implementations keep the ISA honest and drove the **ISA standardization** (RFC 9669)

::: warn
For production code in 2025–2026, **clang remains the default** in every major project; test GCC builds in CI if you need them.
:::
:::
:::

## BTF: the BPF Type Format {.xdense .code}

::: columns
::: column
- **What**: a compact type-information format (a few MB for the whole kernel, versus hundreds of MB of DWARF)
- **Encodes**: integers, pointers, arrays, `struct`/`union` with member offsets and bitfields, `enum`/`enum64`, `typedef`, `const`/`volatile`, function prototypes, functions, global variables (`VAR`, `DATASEC`), `decl_tag` and `type_tag` annotations
- **`.BTF.ext`** (in BPF objects only): per-function info, line info (source line of every instruction) and **CO-RE relocation records**
- **Used by**: the verifier (typed pointers for `fentry`, `tp_btf`, LSM, iterators, kfuncs), map pretty printing, `bpftool`, CO-RE, `bpftrace` (no kernel headers needed)
- **Sources**: `/sys/kernel/btf/vmlinux` (kernel built with `CONFIG_DEBUG_INFO_BTF=y`, 5.4+); one file per module in `/sys/kernel/btf/<module>` with `CONFIG_DEBUG_INFO_BTF_MODULES=y` (5.11+) — module BTF is **split BTF** on top of `vmlinux`
:::
::: column
```sh
# Generate vmlinux.h for the running kernel
bpftool btf dump file /sys/kernel/btf/vmlinux format c \
        > vmlinux.h

# Module BTF: give the base explicitly
bpftool -B /sys/kernel/btf/vmlinux \
        btf dump file /sys/kernel/btf/nf_conntrack format c

# BTF of a loaded program or map
bpftool btf list
bpftool btf dump id 42
bpftool btf dump map name my_map

# DWARF -> BTF (what the kernel build does)
pahole -J vmlinux          # package: dwarves
```

- Every major distribution enables BTF: Ubuntu 20.10+, Debian 11+, Fedora 31+, RHEL 8.2+, SUSE 15 SP3+
- `pahole` (dwarves) is a build dependency of a BTF kernel; its version limits which BTF features the kernel gets
:::
:::

## `vmlinux.h`: one header for every kernel type {.xdense .code}

::: columns
::: column
- Generated from BTF: **all** types of the kernel (~150,000 lines for an Ubuntu 6.8 kernel), in one header, wrapped in `preserve_access_index` for CO-RE
- Replaces `linux/*.h` + kernel headers: no `linux-headers` package needed, no header/config mismatch
- **Contains types only**: no `#define` constants and no macros (`ETH_P_IP`, `TC_ACT_OK`, `AF_INET`, `PAGE_SIZE`, …) — redefine the few you need, or include `bpf/bpf_endian.h` and small local headers
- Do not mix with `<linux/bpf.h>`, `<linux/ip.h>`: duplicate definitions. Choose **either** `vmlinux.h` **or** UAPI headers (fine for XDP/tc programs that need no kernel internals)
- Generate it from the **oldest or most featureful** kernel you target? Neither matters much with CO-RE: missing fields are handled at load time; just guard them
:::
::: column
```sh
# From the build host
bpftool btf dump file /sys/kernel/btf/vmlinux \
        format c > vmlinux.h

# From a kernel image / another machine's BTF
bpftool btf dump file /boot/vmlinux-6.8.0 format c > vmlinux.h

# Vendored, per architecture
git clone https://github.com/libbpf/vmlinux.h
ls vmlinux.h/include/   # one directory per architecture
```

```c
#include "vmlinux.h"           /* types           */
#include <bpf/bpf_helpers.h>   /* SEC, maps, helpers */
#include <bpf/bpf_tracing.h>   /* BPF_PROG, PT_REGS_* */
#include <bpf/bpf_core_read.h> /* BPF_CORE_READ    */
#include <bpf/bpf_endian.h>    /* bpf_htons()      */
#define ETH_P_IP 0x0800        /* not in vmlinux.h */
```
:::
:::

## CO-RE: Compile Once – Run Everywhere {.image}

![](diagrams/e-core-flow.svg)

::: credit
CO-RE was designed by Andrii Nakryiko (Meta) — <https://nakryiko.com/posts/bpf-portability-and-co-re/>
:::

## CO-RE: how relocations work {.xdense .tight}

- `vmlinux.h` wraps every type in `#pragma clang attribute push (__attribute__((preserve_access_index)), apply_to = record)`
- Every access to a field of such a type is compiled with a **relocation record** in `.BTF.ext` ("access `task_struct` → `real_parent` → `tgid`") instead of a hard-coded offset
- At load time, the loader finds the matching types in the **target kernel's BTF** — by name, ignoring any `___suffix` — and rewrites the instruction

| Relocation kind | Patches | C helper (`bpf_core_read.h`) |
|---|---|---|
| Field byte offset | Load/store offsets | implicit, `BPF_CORE_READ()` |
| Field existence | `1`/`0` constant | `bpf_core_field_exists(s->f)` |
| Field size / signedness / bitfield shifts | Constants, shifts | `bpf_core_field_size()`, `BPF_CORE_READ_BITFIELD_PROBED()` |
| Type existence / size / match | Constants | `bpf_core_type_exists(T)`, `bpf_core_type_size(T)`, `bpf_core_type_matches(T)` |
| Enum value existence / value | Constants | `bpf_core_enum_value_exists(E, V)`, `bpf_core_enum_value(E, V)` |
| Local/target type ID | BTF IDs | `bpf_core_type_id_local()`, `bpf_core_type_id_kernel()` |

::: tip
A relocation that cannot be resolved does not fail the load: the instruction is **poisoned** and the program is rejected only if that code path is reachable. Guard optional fields with `bpf_core_field_exists()` so dead branches are eliminated.
:::

## CO-RE in practice: reading kernel data {.xcode .xdense}

::: columns
::: column
```c
#include "vmlinux.h"
#include <bpf/bpf_helpers.h>
#include <bpf/bpf_core_read.h>
#include <bpf/bpf_tracing.h>

SEC("tp/sched/sched_process_exec")
int on_exec(void *ctx)
{
    struct task_struct *t = (void *)bpf_get_current_task();
    pid_t ppid;
    char comm[16];

    /* t->real_parent->tgid, relocated, via bpf_probe_read_kernel */
    ppid = BPF_CORE_READ(t, real_parent, tgid);

    /* Same, into a variable / a string */
    BPF_CORE_READ_INTO(&ppid, t, real_parent, tgid);
    BPF_CORE_READ_STR_INTO(&comm, t, comm);

    bpf_printk("ppid=%d comm=%s", ppid, comm);
    return 0;
}
```
:::
::: column
**BTF-enabled program types read directly**

```c
SEC("fentry/do_unlinkat")
int BPF_PROG(on_unlink, int dfd, struct filename *name)
{
    struct task_struct *t = bpf_get_current_task_btf();
    /* plain C dereferences: the verifier knows
       the BTF types, and offsets are still CO-RE */
    pid_t ppid = t->real_parent->tgid;
    bpf_printk("%s by ppid %d", name->name, ppid);
    return 0;
}
```

- `fentry`/`fexit`, `tp_btf`, `lsm`, `iter` and `struct_ops` programs get **typed pointers**: no `bpf_probe_read_*` needed
- `kprobe` and classic tracepoints must use `BPF_CORE_READ()` (an explicit probe read)
- `BPF_CORE_READ_USER()` is the variant for user-space memory
:::
:::

## CO-RE: surviving kernel changes {.xcode .xdense}

::: columns
::: column
**Struct flavors** — `task_struct.state` was renamed `__state` in Linux 5.14:

```c
struct task_struct___pre514 {
    long state;
} __attribute__((preserve_access_index));

struct task_struct___514 {
    unsigned int __state;
} __attribute__((preserve_access_index));

static __always_inline long task_state(void *t)
{
    if (bpf_core_field_exists(
            ((struct task_struct___514 *)t)->__state))
        return BPF_CORE_READ(
            (struct task_struct___514 *)t, __state);
    return BPF_CORE_READ(
        (struct task_struct___pre514 *)t, state);
}
```

The `___suffix` is ignored when matching: both flavors match the kernel's `task_struct`.
:::
::: column
**Kernel configuration and symbols as externs** (resolved by libbpf at load time)

```c
extern int LINUX_KERNEL_VERSION __kconfig;
extern bool CONFIG_PREEMPT_RT __kconfig __weak;
extern const void bpf_prog_active __ksym;

if (LINUX_KERNEL_VERSION >= KERNEL_VERSION(5, 14, 0))
    /* ... */;
if (CONFIG_PREEMPT_RT)   /* 0 if not set (__weak) */
    /* ... */;
```

**Optional program and kfunc**

```c
/* skip loading on old kernels, from user space: */
bpf_program__set_autoload(skel->progs.on_unlink,
                          false);
/* kfunc may be missing: */
if (bpf_ksym_exists(bpf_task_acquire)) { /* ... */ }
```

`__weak` makes a missing symbol or option resolve to `0`/`NULL` instead of failing the load.
:::
:::

## CO-RE vs. BCC run-time compilation {.dense}

| | **BCC** (run-time compile) | **CO-RE** (libbpf and friends) |
|---|---|---|
| Compilation | On every target, at every start | Once, on the build host |
| Kernel structure layout | From the **installed kernel headers** | From kernel **BTF** at load time |
| Dependencies on the target | LLVM/clang libraries, kernel headers (`linux-headers-$(uname -r)`) | None beyond the binary (plus BTF) |
| Typical binary size | Python + ~100 MB of shared libraries | A few hundred KB to a few MB, often static |
| Startup | Seconds of CPU and hundreds of MB of RAM to compile | Milliseconds |
| Kernel-dependent code | `#if LINUX_VERSION_CODE` / `#ifdef` at compile time on the target | `bpf_core_field_exists()`, `__kconfig`, struct flavors, autoload |
| Errors | Discovered on the target, at run time | Compile errors in CI; relocation errors at load time |
| Embedded / constrained targets | Impractical | Practical (arm64 appliances, Android uses its own loader) |

::: tip
Migration guide from BCC to libbpf: <https://nakryiko.com/posts/bcc-to-libbpf-howto-guide/>
:::

## Kernels without BTF: BTFHub and `min_core_btf` {.dense}

::: columns
::: column
- **Problem**: older distribution kernels (e.g. Ubuntu 18.04/20.04 GA kernels, CentOS/RHEL 7, early RHEL 8, Amazon Linux 2 older kernels) lack `/sys/kernel/btf/vmlinux`
- **BTFHub** (Aqua Security): BTF files **extracted from distribution debug packages**, one per kernel build
  - Tooling: <https://github.com/aquasecurity/btfhub>
  - Archive: <https://github.com/aquasecurity/btfhub-archive>
- A full BTF file is a few MB per kernel; thousands of kernels add up
- **`bpftool gen min_core_btf`** keeps only the types your objects actually use: typically a few KB per kernel — small enough to embed **all of them** in the binary
:::
::: column
```sh
# Reduce one full kernel BTF to what prog.bpf.o needs
bpftool gen min_core_btf \
    5.4.0-42-generic.btf min-5.4.0-42.btf prog.bpf.o

# Several objects can share one reduced file
bpftool gen min_core_btf full.btf min.btf a.bpf.o b.bpf.o
```

```c
/* Loader: pick the BTF for the running kernel */
LIBBPF_OPTS(bpf_object_open_opts, opts,
            .btf_custom_path = "/usr/share/app/btf/min-5.4.0-42.btf");
skel = prog_bpf__open_opts(&opts);
```

- Used by Tracee, Inspektor Gadget and Kyanos (`make btfgen`)
- cilium/ebpf: `ebpf.CollectionOptions{Programs: ebpf.ProgramOptions{KernelTypes: spec}}`
:::
:::

## libbpf: the reference loader (recap) {.dense}

- **What**: the canonical C library to load and manage BPF objects; developed **inside the kernel tree** (`tools/lib/bpf`) and mirrored to <https://github.com/libbpf/libbpf> for packaging
- **License**: LGPL-2.1 OR BSD-2-Clause — **Install**: `libbpf-dev` / `libbpf-devel`, or vendor it as a Git submodule and link statically
- **Version policy**: libbpf 1.0 (2022) removed the deprecated APIs; the ABI is stable since, new symbols are added in versioned sections (`LIBBPF_1.x.0`)
- Everything in section XIV (objects, programs, maps, links, opts structures) applies; this section focuses on the **tooling around it**

| Component | Role |
|---|---|
| `bpf/bpf_helpers.h`, `bpf_tracing.h`, `bpf_core_read.h`, `bpf_endian.h` | Kernel-side headers: `SEC()`, map definitions, `BPF_PROG`/`BPF_KPROBE`/`BPF_KSYSCALL`, CO-RE macros |
| `libbpf.h`, `bpf.h` | User-space API: high-level objects / low-level syscall wrappers |
| `usdt.bpf.h` | USDT (user statically defined tracepoints) support, attach with `bpf_program__attach_usdt()` |
| BPF static linker | `bpftool gen object`, `bpf_linker__*()` API |
| `skel_internal.h` | Runtime of light skeletons |

## `SEC()` names understood by libbpf {.xdense .tight}

| `SEC("…")` | Program type / attach | Context macro | Auto-attach |
|---|---|---|---|
| `kprobe/do_unlinkat`, `kretprobe/do_unlinkat` | kprobe | `BPF_KPROBE`, `BPF_KRETPROBE` | yes |
| `ksyscall/execve`, `kretsyscall/execve` | kprobe on the arch-specific syscall symbol | `BPF_KSYSCALL` | yes |
| `uprobe//usr/lib/x86_64-linux-gnu/libc.so.6:malloc`, `uretprobe/…` | uprobe (path, `:function[+offset]`) | `BPF_UPROBE`, `BPF_URETPROBE` | yes |
| `usdt/<path>:<provider>:<name>` | USDT probe (`usdt.bpf.h`) | `BPF_USDT` | yes |
| `tp/sched/sched_switch` (alias `tracepoint/…`) | tracepoint | struct from `vmlinux.h` (`trace_event_raw_*`) | yes |
| `raw_tp/sched_switch`, `tp_btf/sched_switch` | raw tracepoint (typed with BTF for `tp_btf`) | `BPF_PROG` | yes |
| `fentry/do_unlinkat`, `fexit/…`, `fmod_ret/…` | BPF trampoline (5.5+) | `BPF_PROG` | yes |
| `lsm/file_open`, `lsm.s/…` | BPF LSM (`.s` = sleepable) | `BPF_PROG` | yes |
| `iter/task`, `iter/bpf_map_elem` | BPF iterator | `struct bpf_iter__task *` | link, then `bpf_iter_create()` |
| `xdp`, `tc`, `tcx/ingress`, `netkit/primary` | XDP / tc / tcx / netkit | `struct xdp_md *`, `struct __sk_buff *` | xdp/tc: no (needs ifindex) |
| `cgroup_skb/ingress`, `cgroup/connect4`, `sockops` | cgroup hooks | `__sk_buff`, `bpf_sock_addr`, `bpf_sock_ops` | no (needs a cgroup fd) |
| `struct_ops/…` (map in `.struct_ops.link`) | TCP congestion control, sched_ext, HID | `BPF_PROG` | via the struct_ops map |
| `perf_event`, `socket`, `syscall` | perf sampling, socket filter, syscall program | `bpf_perf_event_data`, `__sk_buff` | no |

Full list: <https://docs.kernel.org/bpf/libbpf/program_types.html>

## libbpf-bootstrap: the starting template {.xdense .code}

::: columns
::: column
- **What**: a scaffolding repository with small, complete libbpf applications and a reusable Makefile/CMake setup — <https://github.com/libbpf/libbpf-bootstrap>
- **License**: BSD-3-Clause (examples carry their own SPDX headers)
- **Vendors** `libbpf`, `bpftool` and per-architecture `vmlinux.h` (<https://github.com/libbpf/vmlinux.h>) as submodules: nothing to install but clang, libelf and zlib
- C examples (`examples/c`), among others:
  - `minimal` — hello world with `bpf_printk`
  - `bootstrap` — realistic app: `.rodata` config, hash map, ring buffer, `argp` CLI
  - `uprobe`, `kprobe`, `fentry`, `usdt`, `ksyscall`
  - `tc`, `sockfilter`, `profile` (perf events + stack traces), `task_iter`, `lsm`
- Rust examples (`examples/rust`) use libbpf-rs
:::
::: column
```sh
git clone --recurse-submodules \
    https://github.com/libbpf/libbpf-bootstrap
cd libbpf-bootstrap/examples/c
make minimal bootstrap        # or: cmake -B build && cmake --build build
sudo ./bootstrap -d 100       # only processes living > 100 ms
sudo cat /sys/kernel/tracing/trace_pipe   # for ./minimal
```

What the Makefile does for each `APP`:

1. build `libbpf.a` and `bpftool` from the submodules
2. `clang -g -O2 --target=bpf -D__TARGET_ARCH_$(ARCH) … APP.bpf.c`
3. `llvm-strip -g APP.bpf.o`
4. `bpftool gen skeleton APP.bpf.o > APP.skel.h`
5. compile `APP.c` and link statically with `libbpf.a -lelf -lz`

The labs of this repository (`labs/07`, `labs/08`) follow the same layout.
:::
:::

## `bpftool gen skeleton`: generated loader code {.xcode .xdense}

::: columns
::: column
```sh
bpftool gen skeleton prog.bpf.o > prog.skel.h
bpftool gen skeleton prog.bpf.o name prog > prog.skel.h
```

```c
#include "prog.skel.h"

struct prog_bpf *skel = prog_bpf__open();
if (!skel) return 1;

skel->rodata->target_pid = pid;      /* before load */
bpf_map__set_max_entries(skel->maps.events, 1 << 20);

if (prog_bpf__load(skel))   goto out; /* CO-RE, verifier */
if (prog_bpf__attach(skel)) goto out; /* all auto-attachable */

skel->bss->counter = 0;              /* live, mmap()ed */
/* skel->progs.handle_exec, skel->maps.events,
   skel->links.handle_exec ... */
out:
prog_bpf__destroy(skel);
```
:::
::: column
**What the header contains** (verified with bpftool 7.4)

- `struct prog_bpf` with typed `progs`, `maps`, `links`, and pointers to `bss`, `data`, `rodata` mapped to the program's **global variables**
- `prog_bpf__open()`, `__open_opts()`, `__open_and_load()`, `__load()`, `__attach()`, `__detach()`, `__destroy()`
- `prog_bpf__elf_bytes()`: the **whole BPF object embedded** as a byte array — the binary is self-contained
- A C++ section (`#ifdef __cplusplus`) with static member functions: `prog_bpf::open()`, `::load()`, `::attach()`, …

::: tip
`const volatile` globals land in `.rodata`: set them between open and load and the verifier treats them as **constants** (dead-code elimination of disabled features).
:::
:::
:::

## Static linking and subskeletons {.dense}

::: columns
::: column
**BPF static linker** (libbpf 0.4+): combine several `.bpf.o` into one object

```sh
clang ... -c lib.bpf.c  -o lib.bpf.o
clang ... -c main.bpf.c -o main.bpf.o
bpftool gen object app.bpf.o main.bpf.o lib.bpf.o
bpftool gen skeleton app.bpf.o > app.skel.h
```

- `extern` functions, maps and variables are resolved across objects
- `static` / `__hidden` keep symbols private to one object
- `__weak` definitions can be overridden by a strong one
- Lets teams ship **BPF libraries** as `.bpf.o` files
:::
::: column
**Subskeleton**: the user-space half of a BPF library

```sh
bpftool gen subskeleton lib.bpf.o name lib > lib.subskel.h
```

```c
/* library code, given the final linked object */
struct lib *ls = lib__open(bpf_object);
ls->bss->lib_counter;     /* its own globals */
ls->maps.lib_map;         /* its own maps    */
```

- The library does not need to know the final application's skeleton
- Use it when a reusable BPF component (helpers, maps, programs) is linked into several applications
:::
:::

## Light skeletons (`bpftool gen skeleton -L`) {.dense}

::: columns
::: column
- `-L` (`--use-loader`) generates a **loader program** (`BPF_PROG_TYPE_SYSCALL`) that creates the maps and loads the programs **from inside the kernel**
- The generated header depends only on `bpf/skel_internal.h` — **no libbpf, libelf or zlib at run time**
- Used by the kernel itself: `kernel/bpf/preload` (the `maps.debug`/`progs.debug` iterators in bpffs, `CONFIG_BPF_PRELOAD`), and by early HID-BPF versions
- Basis of the work on **signed BPF programs**: the loader program and its data can be signed as one blob
:::
::: column
```sh
bpftool gen skeleton -L prog.bpf.o > prog.lskel.h
```

| | Skeleton | Light skeleton |
|---|---|---|
| Run-time dependency | libbpf, libelf, zlib | none (header only) |
| API objects | `struct bpf_program *`, `bpf_map *` | file descriptors |
| CO-RE | in libbpf (user space) | in the kernel (5.17+) |
| Kernel requirement | any BPF kernel | `BPF_PROG_TYPE_SYSCALL` (5.14+) |
| Typical users | applications | kernel, minimal loaders |
:::
:::

## A clean libbpf project layout {.xcode}

::: columns
::: column
```text
myapp/
├── Makefile
├── include/vmlinux.h        # generated or vendored per arch
├── src/
│   ├── myapp.h              # types shared by BPF and user space
│   ├── myapp.bpf.c          # kernel side
│   └── myapp.c              # user side, includes myapp.skel.h
├── btf/                     # optional: min_core_btf files
└── third_party/libbpf, bpftool   (submodules, optional)
```

**CMake** (libbpf-bootstrap provides `FindBpfObject.cmake`):

```cmake
find_package(BpfObject REQUIRED)
bpf_object(myapp myapp.bpf.c)          # -> myapp.skel.h
add_executable(myapp myapp.c)
target_link_libraries(myapp myapp_skel)
```
:::
::: column
```make
ARCH    := $(shell uname -m | sed 's/x86_64/x86/;s/aarch64/arm64/')
CLANG   ?= clang
BPFTOOL ?= bpftool
CFLAGS  := -g -O2 -Wall
LIBS    := $(shell pkg-config --libs libbpf) -lelf -lz

myapp: src/myapp.c src/myapp.skel.h
	$(CC) $(CFLAGS) -Isrc $< $(LIBS) -o $@

src/%.skel.h: src/%.bpf.o
	$(BPFTOOL) gen skeleton $< > $@

src/%.bpf.o: src/%.bpf.c src/myapp.h include/vmlinux.h
	$(CLANG) $(CFLAGS) --target=bpf -D__TARGET_ARCH_$(ARCH) \
	    -Iinclude -c $< -o $@
	llvm-strip -g $@

include/vmlinux.h:
	$(BPFTOOL) btf dump file /sys/kernel/btf/vmlinux \
	    format c > $@
```

Full working version: `labs/common.mk` in this repository.
:::
:::

## cilium/ebpf: pure-Go eBPF library {.xdense .code}

::: columns
::: column
- **What**: a pure-Go library (no cgo, no libbpf) to load, attach and manage eBPF programs — <https://github.com/cilium/ebpf>, docs <https://ebpf-go.dev>
- **License**: MIT
- **Users**: Cilium, Tetragon, Inspektor Gadget, Grafana Beyla, Pyroscope, Datadog agent
- **Requirements**: a supported Go release; tested on kernel.org LTS kernels; bpf_link needs 5.7+
- **Packages**:
  - `ebpf` — `CollectionSpec`, `Collection`, `Map`, `Program`
  - `link` — kprobes, uprobes, tracepoints, XDP, tcx, cgroup, iterators, …
  - `ringbuf`, `perf` — event readers
  - `btf` — parse BTF, CO-RE relocations in Go
  - `rlimit` — `RemoveMemlock()` on pre-5.11 kernels
  - `cmd/bpf2go` — code generator
:::
::: column
**bpf2go** compiles the C program with clang and generates Go bindings + an embedded object:

```go
//go:generate go tool bpf2go -tags linux counter counter.c
```

```sh
go get -tool github.com/cilium/ebpf/cmd/bpf2go   # Go 1.24+
go generate && go build
```

Generates `counter_bpfel.go`/`_bpfeb.go` + `.o` files, with:

- `counterObjects` — all programs and maps as typed fields
- `loadCounterObjects(&objs, opts)` / `loadCounter()` (spec)
- `-type event` generates a Go struct from a C type in BTF
- Extra clang flags after `--`: `... counter.c -- -I../headers`

Older Go: `//go:generate go run github.com/cilium/ebpf/cmd/bpf2go ...`
:::
:::

## cilium/ebpf: a complete XDP packet counter {.xcode}

::: columns
::: column
**counter.c**

```c
//go:build ignore
#include <linux/bpf.h>
#include <bpf/bpf_helpers.h>

struct {
    __uint(type, BPF_MAP_TYPE_ARRAY);
    __type(key, __u32);
    __type(value, __u64);
    __uint(max_entries, 1);
} pkt_count SEC(".maps");

SEC("xdp")
int count_packets(struct xdp_md *ctx)
{
    __u32 key = 0;
    __u64 *count = bpf_map_lookup_elem(&pkt_count, &key);
    if (count)
        __sync_fetch_and_add(count, 1);
    return XDP_PASS;
}

char __license[] SEC("license") = "Dual MIT/GPL";
```

Adapted from the ebpf-go "Getting Started" guide.
:::
::: column
**main.go**

```go
package main

//go:generate go tool bpf2go -tags linux counter counter.c

import (
    "log"; "net"; "time"
    "github.com/cilium/ebpf/link"
    "github.com/cilium/ebpf/rlimit"
)

func main() {
    if err := rlimit.RemoveMemlock(); err != nil { log.Fatal(err) }
    var objs counterObjects
    if err := loadCounterObjects(&objs, nil); err != nil { log.Fatal(err) }
    defer objs.Close()

    iface, err := net.InterfaceByName("eth0"); if err != nil { log.Fatal(err) }
    l, err := link.AttachXDP(link.XDPOptions{
        Program: objs.CountPackets, Interface: iface.Index})
    if err != nil { log.Fatal(err) }
    defer l.Close()

    for range time.Tick(time.Second) {
        var n uint64
        if err := objs.PktCount.Lookup(uint32(0), &n); err == nil {
            log.Printf("received %d packets", n)
        }
    }
}
```
:::
:::

## libbpfgo: Go bindings over libbpf {.xdense .xcode .tight}

::: columns
::: column
- **What**: Go wrappers (cgo) around libbpf, by Aqua Security — <https://github.com/aquasecurity/libbpfgo>
- **License**: Apache-2.0
- **Built for** Tracee (runtime security); exposes the libbpf API almost 1:1, so libbpf documentation applies
- **Build**: cgo with libbpf linked **statically** (the repo vendors libbpf as a submodule; `make libbpfgo-static`)
- **Pros**: identical behavior to C libbpf (same CO-RE engine, same features as soon as libbpf has them)
- **Cons**: cgo (cross-compilation and static builds are harder), C toolchain needed
:::
::: column
```go
import bpf "github.com/aquasecurity/libbpfgo"

m, err := bpf.NewModuleFromFile("prog.bpf.o")
if err != nil { return err }
defer m.Close()
if err := m.BPFLoadObject(); err != nil { return err }

prog, err := m.GetProgram("handle_execve")
if err != nil { return err }
if _, err := prog.AttachKprobe("__x64_sys_execve"); err != nil {
    return err
}

events := make(chan []byte, 300)
rb, err := m.InitRingBuf("events", events)
if err != nil { return err }
rb.Poll(300)
for data := range events { /* decode */ _ = data }
```

| | cilium/ebpf | libbpfgo |
|---|---|---|
| cgo | no | yes |
| CO-RE engine | Go reimplementation | libbpf |
| Typical use | most Go projects | Tracee, libbpf parity |
:::
:::

## Aya: eBPF entirely in Rust {.xdense .code}

::: columns
::: column
- **What**: write **both** the kernel-side program and the user-space loader in Rust; no libbpf, no BCC, no C toolchain — <https://aya-rs.dev>, <https://github.com/aya-rs/aya>
- **License**: MIT OR Apache-2.0
- **Crates**:
  - `aya` — user-space loader (BTF, CO-RE relocations, maps, links, async with tokio)
  - `aya-ebpf` — `#![no_std]` kernel-side library (program macros, maps, helpers)
  - `aya-log` / `aya-log-ebpf` — `info!()` logging from BPF to user space through a ring buffer
  - `aya-tool` — generates Rust bindings for kernel types from BTF
- **Toolchain**: Rust stable + nightly (BPF target is tier 3), `bpf-linker` (links BPF bitcode with LLVM; its version follows a given LLVM major)
- **Users**: bpfman (Red Hat), and a growing number of networking and security products
:::
::: column
```sh
rustup toolchain install nightly --component rust-src
cargo install bpf-linker
cargo install cargo-generate
cargo generate --name myapp -d program_type=xdp \
      https://github.com/aya-rs/aya-template
cd myapp
RUST_LOG=info cargo run --release \
   --config 'target."cfg(all())".runner="sudo -E"' -- --iface eth0
```

Generated workspace:

- `myapp-ebpf/` — kernel side (`no_std`)
- `myapp-common/` — types shared by both sides
- `myapp/` — user space (tokio, clap)
- older templates: `xtask/` with `cargo xtask build-ebpf` and `cargo xtask run`; recent templates build the eBPF crate from `build.rs`
:::
:::

## Aya: kernel side and user side {.xcode}

::: columns
::: column
**myapp-ebpf/src/main.rs**

```rust
#![no_std]
#![no_main]

use aya_ebpf::{bindings::xdp_action, macros::xdp,
               programs::XdpContext};
use aya_log_ebpf::info;

#[xdp]
pub fn myapp(ctx: XdpContext) -> u32 {
    info!(&ctx, "received a packet");
    xdp_action::XDP_PASS
}

#[cfg(not(test))]
#[panic_handler]
fn panic(_info: &core::panic::PanicInfo) -> ! {
    loop {}
}

#[link_section = "license"]
#[no_mangle]
static LICENSE: [u8; 13] = *b"Dual MIT/GPL\0";
```
:::
::: column
**myapp/src/main.rs** (excerpt)

```rust
use aya::programs::{Xdp, XdpFlags};

let mut ebpf = aya::Ebpf::load(aya::include_bytes_aligned!(
    concat!(env!("OUT_DIR"), "/myapp")))?;
aya_log::EbpfLogger::init(&mut ebpf)?;

let program: &mut Xdp =
    ebpf.program_mut("myapp").unwrap().try_into()?;
program.load()?;
program.attach(&opt.iface, XdpFlags::default())
    .context("try XdpFlags::SKB_MODE")?;

signal::ctrl_c().await?;          // detached on drop
```

- `Ebpf` was named `Bpf` before aya 0.13
- Maps: `HashMap::try_from(...)` on `ebpf.map_mut("COUNTS")`
- Kernel types: `aya-tool generate task_struct > vmlinux.rs`
:::
:::

## libbpf-rs and libbpf-cargo {.xdense .xcode}

::: columns
::: column
- **What**: idiomatic Rust bindings over libbpf, plus a Cargo build integration that generates **Rust skeletons** — <https://github.com/libbpf/libbpf-rs>
- **License**: LGPL-2.1 OR BSD-2-Clause (as libbpf)
- **Model**: kernel side stays **C** (with `vmlinux.h`, full libbpf CO-RE); user side in Rust
- **Users**: the `sched_ext` schedulers (`scx_rusty`, `scx_lavd`, …, in <https://github.com/sched-ext/scx>), libbpf-bootstrap Rust examples, Meta and other production tools
- **vs. Aya**: libbpf-rs gets every libbpf feature as soon as it lands and the kernel side is the same C as everywhere else; Aya removes C entirely
:::
::: column
**build.rs**

```rust
use libbpf_cargo::SkeletonBuilder;

fn main() {
    SkeletonBuilder::new()
        .source("src/bpf/runqslower.bpf.c")
        .build_and_generate("src/bpf/runqslower.skel.rs")
        .unwrap();
}
```

**main.rs** (shape of the generated API)

```rust
mod runqslower { include!("bpf/runqslower.skel.rs"); }
use runqslower::*;

let builder = RunqslowerSkelBuilder::default();
let mut open = builder.open(&mut open_object)?;
open.maps.rodata_data.min_us = 10_000;   // .rodata
let mut skel = open.load()?;
skel.attach()?;
```

Method and field names vary between libbpf-rs releases: check the examples of the version you use.
:::
:::

## BCC, bpftrace and ply: where they fit {.dense}

| Tool | Language | Compiler | Best for | Details |
|---|---|---|---|---|
| **BCC** | Python, C++ and Lua front ends, C for BPF | Embedded clang/LLVM, at run time | 100+ ready-made tools; quick custom tools | Section X; `libbpf-tools/` = CO-RE ports of the tools |
| **bpftrace** | awk-like one-liners and scripts | Embedded LLVM; uses BTF, no headers needed on BTF kernels | Ad-hoc tracing, latency histograms | Section XI |
| **ply** | Small awk-like language | Own compiler, **no LLVM**, tiny binary | Embedded Linux (arm, arm64, mips, powerpc, x86) where LLVM is too big | <https://github.com/iovisor/ply>, GPL-2.0 |

```sh
# ply: count syscalls per process name, the bpftrace equivalent of @[comm] = count()
ply 'kprobe:__x64_sys_* { @[comm] = count(); }'
```

::: tip
Other language bindings exist (Zig, C#, Java, Python over libbpf), but are niche. Projects that need a language without a mature library usually keep the BPF side in C and generate the loader with libbpf.
:::

## eunomia-bpf: packaged, portable eBPF {.xdense .code}

::: columns
::: column
- **What**: a toolchain to build CO-RE programs into **self-describing packages** that a generic runner can load, without writing a loader — <https://github.com/eunomia-bpf/eunomia-bpf>
- **License**: MIT
- **`ecc`**: compiles `prog.bpf.c` (+ an optional header describing events) into `package.json` — the object, its BTF and a description of maps, globals and event types
- **`ecli`**: runs a package from a file or a URL, exposes `const volatile` globals as **command-line options**, prints ring buffer/perf events as text or JSON
- **Wasm**: the user-space part can be written in any language compiled to WebAssembly (`wasm-bpf` project) and distributed as an OCI image
- **Status**: research-driven, used by the bpf-developer-tutorial (section IX); good for learning and demos, less common in production
:::
::: column
```sh
# Compile (container avoids installing the toolchain)
docker run --rm -v $(pwd):/src \
    ghcr.io/eunomia-bpf/ecc-$(uname -m):latest
# or: ./ecc minimal.bpf.c

# Run
sudo ./ecli run package.json
sudo ./ecli run package.json --help   # globals as options

# Run straight from a URL
sudo ./ecli run \
  https://eunomia-bpf.github.io/eunomia-bpf/sigsnoop/package.json
```

The `ecli` and `ecc` binaries are on the project's GitHub release page.
:::
:::

## eBPF outside the Linux kernel {.xdense .tight}

| Project | What | Language / license | Notes |
|---|---|---|---|
| **uBPF** | Embeddable eBPF **interpreter and JIT** (x86-64, arm64) | C, Apache-2.0 — <https://github.com/iovisor/ubpf> | Used by eBPF for Windows, DPDK-style data planes, bpftime |
| **rbpf** | eBPF virtual machine in Rust: interpreter, x86-64 JIT, disassembler | Rust, Apache-2.0 OR MIT — <https://github.com/qmonnet/rbpf> | Its fork became the Solana SBF virtual machine |
| **bpftime** | User-space eBPF runtime: **uprobes and syscall hooks without kernel traps** (binary rewriting), shared maps with the kernel | C++, MIT — <https://github.com/eunomia-bpf/bpftime> | OSDI 2025 paper; runs unmodified libbpf/bpftrace tools; under active development (v2 refactoring) |
| **PREVAIL** | Static **verifier** based on abstract interpretation, polynomial time, supports loops | C++, MIT — <https://github.com/vbpf/ebpf-verifier> | PLDI 2019; used by eBPF for Windows and optionally by bpftime |
| **DPDK BPF library** | Run cBPF/eBPF filters on DPDK packet paths | C, BSD-3-Clause — `librte_bpf` | Loads ELF objects produced by clang |

::: tip
Why run eBPF in user space? **Uprobe overhead**: a kernel uprobe costs a trap and two context switches per hit; bpftime reports up to 10× lower overhead by patching the traced process instead.
:::

## bpftime: user-space uprobes {.dense}

::: columns
::: column
- **Agent** injected into the target (`LD_PRELOAD` or ptrace attach) rewrites functions and syscall sites to call the eBPF program **in the same process**
- **Server** (the "syscall-server") intercepts the `bpf()` calls of an **unmodified** loader and redirects uprobe programs to user space
- Maps live in shared memory; they can also be shared with kernel eBPF programs
- VM backends: LLVM JIT/AOT or uBPF; verifier: PREVAIL or the kernel verifier
:::
::: column
```sh
# Load an unmodified libbpf tool into the bpftime runtime
bpftime load ./example/malloc/malloc

# Start the traced program with the agent
bpftime start ./example/malloc/victim

# or attach to a running process
bpftime attach <PID>
```

::: warn
Research-grade: APIs change between releases and it modifies the traced process. Evaluate it on test systems; kernel uprobes remain the safe default.
:::
:::
:::

## eBPF for Windows {.dense}

::: columns
::: column
- **What**: Microsoft's implementation of eBPF on Windows — <https://github.com/microsoft/ebpf-for-windows>, MIT
- **Goal**: **source compatibility** with Linux eBPF programs that use common hooks and helpers, and a **libbpf-compatible API** for loaders
- **Pipeline**: clang → ELF → **PREVAIL** verification in a user-mode protected service → either **uBPF** (interpreter/JIT) or **`bpf2c`**, which turns bytecode into a signed native Windows driver (compatible with HVCI)
- **Hooks**: XDP-like network hooks, socket `bind`/`connect` (sock_addr), sock_ops; not kprobes or kernel tracepoints
:::
::: column
**Positioning**

- Not a port of the Linux kernel BPF subsystem: a separate runtime, with the same **program format and tooling** (clang, bpftool-like `netsh ebpf`, libbpf API subset)
- Linux-specific programs (kprobes, `task_struct`, Linux helpers) do not run on Windows
- Relevant for cross-platform products (e.g. Cilium on Windows nodes, cross-OS security agents)
- Part of the **eBPF Foundation** effort alongside the Linux implementation and the IETF standardization of the ISA (RFC 9669)
:::
:::

## Libraries compared {.dense .tight}

| Library | Language (user / kernel side) | CO-RE | Target needs | Binary | Maturity | Typical users |
|---|---|---|---|---|---|---|
| **libbpf** | C / C | Yes (reference) | BTF | Small, static possible | Reference, in kernel tree | Kernel selftests, Meta, sched_ext, Falco modern probe |
| **libbpf + light skeleton** | C / C | In kernel (5.17+) | BTF, 5.14+ | Smallest, no libbpf | Specialized | Kernel preload, HID-BPF |
| **cilium/ebpf** | Go / C | Yes (Go) | BTF | Single static Go binary | Very mature | Cilium, Tetragon, Inspektor Gadget, Beyla |
| **libbpfgo** | Go (cgo) / C | Yes (libbpf) | BTF | Static with effort | Mature | Tracee |
| **Aya** | Rust / Rust | Yes (Rust) | BTF | Static Rust binary | Mature, fast-moving | bpfman, security products |
| **libbpf-rs** | Rust / C | Yes (libbpf) | BTF | Static Rust binary | Mature | sched_ext schedulers |
| **BCC** | Python, C++, Lua / C | No (compiles on target) | LLVM + kernel headers | Large | Very mature | Ops tools, prototyping |
| **bpftrace** | DSL | Uses BTF | bpftrace binary (LLVM inside) | Large | Very mature | Ad-hoc tracing |
| **eunomia-bpf** | JSON/Wasm / C | Yes | ecli runner, BTF | ecli + package | Young | Tutorials, demos |

## Feature / kernel version matrix for toolchain choices {.xdense .tight}

| Feature you want | Kernel | User-space support |
|---|---|---|
| Global variables (`.data`, `.bss`, `.rodata`) | 5.2 | libbpf skeleton, cilium/ebpf, Aya |
| Bounded loops accepted by the verifier | 5.3 | compiler only |
| `/sys/kernel/btf/vmlinux` (CO-RE without extra files) | 5.4 | all CO-RE loaders |
| `fentry`/`fexit`, `tp_btf` (BTF-typed tracing) | 5.5 | libbpf, cilium/ebpf, Aya |
| `bpf_link` (owned, safe attachments), BPF LSM | 5.7 | `bpf_program__attach*()`, `link` package |
| Ring buffer, `CAP_BPF`/`CAP_PERFMON` | 5.8 | `ring_buffer__new()`, `ringbuf.NewReader()` |
| Sleepable programs | 5.10 | `lsm.s/`, `fentry.s/` |
| Module BTF; memory cgroup accounting (no memlock rlimit) | 5.11 | libbpf 1.0 skips the rlimit bump when not needed |
| `BPF_PROG_TYPE_SYSCALL` (light skeleton loader) | 5.14 | `bpftool gen skeleton -L` |
| `bpf_loop()` helper | 5.17 | compiler only |
| tcx and `-mcpu=v4` instructions | 6.6 | libbpf 1.3+, cilium/ebpf `link.AttachTCX` |
| netkit devices | 6.7 | libbpf 1.3+ |
| BPF arena (shared kernel/user memory) | 6.9 | libbpf 1.4+ |
| sched_ext (scheduler in BPF) | 6.12 | libbpf / libbpf-rs (scx) |

::: tip
Probe instead of comparing version numbers: distributions backport BPF features (RHEL kernels in particular). `bpftool feature probe kernel` lists program types, map types and helpers actually available.
:::

## Which toolchain should I pick? {.xdense .tight}

| Situation | Recommended | Why |
|---|---|---|
| Investigate a production issue **now** | bpftrace, BCC tools (`*-bpfcc`) | Nothing to build; one-liners |
| Kernel-close C codebase, smallest footprint | libbpf + skeleton (libbpf-bootstrap) | Reference implementation, every feature first |
| Cloud-native agent, Kubernetes ecosystem | cilium/ebpf + bpf2go | No cgo, easy cross-compile, huge user base |
| Rust product, memory safety on both sides | Aya | One language, one build system |
| Rust user space, C kernel side, newest libbpf features | libbpf-rs | libbpf parity; sched_ext uses it |
| Embedded device, no space for LLVM | libbpf static binary + vendored `vmlinux.h`; ply for scripts | No compiler on the target |
| Old kernels without BTF | CO-RE + BTFHub + `min_core_btf` | Still compile once |
| Teaching, demos, distributing programs as data | eunomia-bpf | No loader to write |
| Same program on Linux and Windows | libbpf API + eBPF for Windows | Common source, common loader API |

::: warn
Whatever the library, the **kernel side is the hard part**: verifier limits, helper availability per program type and kernel version. The user-space language matters less than people think.
:::

## Cross-compiling for arm64 {.dense}

::: columns
::: column
- BPF bytecode is architecture-independent **except**:
  - `__TARGET_ARCH_<arch>` selects the `pt_regs` layout used by `PT_REGS_PARM1()`, `BPF_KPROBE()`, `BPF_KSYSCALL()`, `BPF_UPROBE()` (`x86`, `arm64`, `arm`, `s390`, `riscv`, `powerpc`, `mips`, `loongarch`)
  - `vmlinux.h` differs per architecture (`pt_regs`, arch-specific structs): generate it from an **arm64 kernel's BTF**, or use the per-arch headers of <https://github.com/libbpf/vmlinux.h>
  - Endianness: `bpfel` for arm64 and x86-64, `bpfeb` for s390x
- The user-space loader is cross-compiled normally (`aarch64-linux-gnu-gcc`, `GOARCH=arm64`, `cargo --target aarch64-unknown-linux-gnu`)
:::
::: column
```sh
# Kernel side: same clang, different defines and vmlinux.h
clang -g -O2 --target=bpfel -D__TARGET_ARCH_arm64 \
      -Iinclude/arm64 -c prog.bpf.c -o prog.bpf.o
bpftool gen skeleton prog.bpf.o > prog.skel.h

# User side: cross compiler + arm64 libbpf, libelf, zlib
aarch64-linux-gnu-gcc -static -O2 prog.c \
      -I$SYSROOT/usr/include -L$SYSROOT/usr/lib \
      -lbpf -lelf -lz -o prog

# vmlinux.h for arm64 from a target's BTF file
bpftool btf dump file vmlinux-arm64.btf format c \
      > include/arm64/vmlinux.h
```

bpf2go: `-target arm64` (or `amd64`) sets endianness **and** `__TARGET_ARCH_*`; `-target bpfel,bpfeb` builds both endiannesses.
:::
:::

## Unit-testing programs with `BPF_PROG_TEST_RUN` {.xcode .xdense}

::: columns
::: column
```c
#include "xdp_filter.skel.h"

int test_drops_icmp(void)
{
    struct xdp_filter_bpf *skel = xdp_filter_bpf__open_and_load();
    unsigned char pkt[64] = { /* Ethernet + IPv4 + ICMP */ };
    int err;

    LIBBPF_OPTS(bpf_test_run_opts, topts,
        .data_in      = pkt,
        .data_size_in = sizeof(pkt),
        .repeat       = 1);

    err = bpf_prog_test_run_opts(
            bpf_program__fd(skel->progs.xdp_filter), &topts);

    int ok = !err && topts.retval == XDP_DROP;
    xdp_filter_bpf__destroy(skel);
    return ok ? 0 : -1;
}
```
:::
::: column
- The kernel runs the program **once (or `repeat` times) on a synthetic input** — no interface, no traffic, no attachment
- Returns the program's return value, the modified packet (`data_out`) and the average run time (`duration`, in ns) — a micro-benchmark for free
- Supported for networking programs (XDP, tc, socket filters, flow dissector, …), raw tracepoints, `syscall` programs and some tracing types
- Same API in Go (`prog.Run(&ebpf.RunOptions{Data: pkt})`) and Rust
- Still needs privileges: run the tests in a **VM per kernel version** in CI (`vmtest`, `virtme-ng`), like the kernel selftests

::: tip
Combine with a **verifier-only** CI job: `bpftool prog loadall prog.bpf.o /sys/fs/bpf/t` on each target kernel catches "rejected on kernel X" regressions before release.
:::
:::
:::

## Developer workflow checklist {.dense}

::: columns
::: column
**Build**

- Pin clang/LLVM and libbpf versions in CI; set `-mcpu` explicitly
- Vendor `vmlinux.h` per architecture (or regenerate it from a pinned BTF) for reproducible builds
- `-g -O2 -Wall`, then `llvm-strip -g` before embedding
- Keep shared structs in one header included by both sides; generate Go/Rust types from BTF (`bpf2go -type`, `aya-tool`) instead of duplicating them

**Test**

- Run the verifier in CI: `bpftool prog loadall` or `BPF_PROG_TEST_RUN` (`bpf_prog_test_run_opts()`) in a VM with several kernels (e.g. `vmtest`, `virtme-ng`)
:::
::: column
**Portability**

- Use CO-RE accessors everywhere, `bpf_core_field_exists()` for optional fields, `__kconfig`/`__weak` for options
- Probe features at start-up (`bpftool feature probe`, `libbpf_probe_bpf_prog_type()`, `libbpf_probe_bpf_helper()`) and disable programs with `bpf_program__set_autoload(prog, false)`
- Ship `min_core_btf` files for kernels without BTF

**Operations**

- Name programs and maps clearly: they show up in `bpftool prog`/`map` and in incident reviews
- Print the verifier log on load failure (`kernel_log_level`, `ebpf.VerifierError`)
:::
:::

# XVIII. Kernel Reference

## About this reference section

- A **cheat-sheet section**: the tables you keep open while writing, loading or debugging eBPF programs
- Sources, checked for this deck:
  - the kernel UAPI header `include/uapi/linux/bpf.h` (as mirrored by libbpf `master`, 2026)
  - libbpf `src/libbpf.c` (`section_defs[]`) and `src/bpf_helpers.h` (libbpf 1.x)
  - the BCC feature table `docs/kernel-versions.md` and the kernel documentation <https://docs.kernel.org/bpf/>
- **Minimum kernel** columns give the **mainline** version that introduced a feature: distribution kernels (RHEL, SLES, Ubuntu HWE/OEM) often **backport** BPF features, so always **probe** instead of comparing version numbers

::: tip
`bpftool feature probe` (end of this section) tells you what *your* kernel supports: program types, map types, helpers per program type, and the relevant Kconfig options.
:::

## The bpf() system call {.dense}

```c
#include <linux/bpf.h>
int bpf(int cmd, union bpf_attr *attr, unsigned int size);
```

- **One** multiplexed system call for everything: `cmd` selects the operation, `union bpf_attr` holds one anonymous struct per command
- glibc has **no wrapper**: call `syscall(__NR_bpf, cmd, &attr, sizeof(attr))`, or better, use the **libbpf** low-level API (`bpf_map_create()`, `bpf_prog_load()`, `bpf_link_create()`, … in `<bpf/bpf.h>`)
- **Returns** a new **file descriptor** for the object-creating commands (maps, programs, links, BTF, iterators, tokens), `0` on success otherwise, `-1` + `errno` on error
- `attr` is **extensible**: user space passes `size`; fields the kernel does not know must be **zero**, otherwise the call fails with `E2BIG`. This is how one binary runs on older and newer kernels
- Every kernel object is **reference-counted**: it lives as long as an FD, a pin in bpffs, a link or an attachment holds it

## bpf() commands (1/2): maps and programs {.xdense .tight}

| Command | Purpose | Since |
|---|---|---|
| `BPF_MAP_CREATE` | Create a map, return its FD | 3.18 |
| `BPF_MAP_LOOKUP_ELEM` / `UPDATE_ELEM` / `DELETE_ELEM` | Element access from user space | 3.18 |
| `BPF_MAP_GET_NEXT_KEY` | Iterate over keys (`NULL` key → first key since 4.12) | 3.18 |
| `BPF_MAP_LOOKUP_AND_DELETE_ELEM` | Pop (queue/stack); hash maps since 5.14 | 4.20 |
| `BPF_MAP_FREEZE` | Make a map read-only **from user space** for good (`.rodata`) | 5.2 |
| `BPF_MAP_LOOKUP_BATCH`, `LOOKUP_AND_DELETE_BATCH`, `UPDATE_BATCH`, `DELETE_BATCH` | Bulk access: one syscall for many elements | 5.6 |
| `BPF_PROG_LOAD` | Verify, JIT and load a program, return its FD | 3.18 |
| `BPF_PROG_ATTACH` / `BPF_PROG_DETACH` | Legacy attach (cgroups, sockmap, flow dissector, lirc…), no link | 4.10 |
| `BPF_PROG_TEST_RUN` (alias `BPF_PROG_RUN`) | Run a program on a **synthetic input** (packet, ctx) and get the return value, the output data and the duration | 4.12 |
| `BPF_PROG_QUERY` | List programs attached to a cgroup / netdev / hook | 4.15 |
| `BPF_PROG_BIND_MAP` | Keep a map alive as long as the program (e.g. metadata map) | 5.10 |
| `BPF_RAW_TRACEPOINT_OPEN` | Attach raw_tp / tp_btf / fentry / fexit / LSM (legacy path, now via links) | 4.17 |
| `BPF_TASK_FD_QUERY` | Which program and probe hides behind an FD of a process | 4.18 |

## bpf() commands (2/2): objects, BTF, links, tokens {.xdense .tight}

| Command | Purpose | Since |
|---|---|---|
| `BPF_OBJ_PIN` / `BPF_OBJ_GET` | Pin an object in **bpffs** / open a pinned object | 4.4 |
| `BPF_PROG_GET_NEXT_ID`, `BPF_MAP_GET_NEXT_ID`, `BPF_BTF_GET_NEXT_ID`, `BPF_LINK_GET_NEXT_ID` | Enumerate all objects of a type system-wide (`CAP_SYS_ADMIN`) | 4.13+ |
| `BPF_PROG_GET_FD_BY_ID`, `BPF_MAP_GET_FD_BY_ID`, `BPF_BTF_GET_FD_BY_ID`, `BPF_LINK_GET_FD_BY_ID` | Get an FD from a global ID (what `bpftool … id N` does) | 4.13+ |
| `BPF_OBJ_GET_INFO_BY_FD` | `struct bpf_prog_info` / `bpf_map_info` / `bpf_btf_info` / `bpf_link_info` | 4.13 |
| `BPF_BTF_LOAD` | Load BTF type information (needed for CO-RE, maps with BTF, global data) | 4.18 |
| `BPF_LINK_CREATE` | Attach a program and return a **bpf_link** FD (modern attach API) | 5.7 |
| `BPF_LINK_UPDATE` | Atomically **replace** the program behind a link | 5.7 |
| `BPF_LINK_DETACH` | Force-detach a link while FDs to it still exist | 5.9 |
| `BPF_ENABLE_STATS` | Turn on run-time statistics (`run_time_ns`, `run_cnt`) while the FD is open | 5.8 |
| `BPF_ITER_CREATE` | Create a readable FD from an iterator link (`cat` it like a file) | 5.8 |
| `BPF_TOKEN_CREATE` | Create a **BPF token** from a bpffs instance: delegated, scoped BPF rights for a container | 6.9 |
| `BPF_PROG_STREAM_READ_BY_FD`, `BPF_PROG_ASSOC_STRUCT_OPS`, `BPF_PROG_STREAM_OPEN` | **Newest UAPI** (2025–2026): per-program stdout/stderr streams, struct_ops association | recent |

## Program types (1/4): networking {.xdense .tight}

| `BPF_PROG_TYPE_*` | Context (`ctx`) | libbpf `SEC()` | Attached with | Since |
|---|---|---|---|---|
| `SOCKET_FILTER` | `struct __sk_buff` | `socket` | `setsockopt(SO_ATTACH_BPF)` | 3.19 |
| `SCHED_CLS` | `struct __sk_buff` | `tcx/ingress`, `tcx/egress`, `tc`, `netkit/primary` | tcx link (6.6+), `tc filter … bpf da` | 4.1 |
| `SCHED_ACT` | `struct __sk_buff` | `action` (legacy) | `tc action` | 4.1 |
| `XDP` | `struct xdp_md` | `xdp`, `xdp.frags`, `xdp/devmap`, `xdp/cpumap` | netlink (`ip link … xdp`) or XDP link | 4.8 |
| `CGROUP_SKB` | `struct __sk_buff` | `cgroup_skb/ingress`, `cgroup_skb/egress` | cgroup (attach or link) | 4.10 |
| `CGROUP_SOCK` | `struct bpf_sock` | `cgroup/sock_create`, `cgroup/post_bind4`… | cgroup | 4.10 |
| `LWT_IN` / `LWT_OUT` / `LWT_XMIT` | `struct __sk_buff` | `lwt_in`, `lwt_out`, `lwt_xmit` | `ip route … encap bpf` | 4.10 |
| `SOCK_OPS` | `struct bpf_sock_ops` | `sockops` | cgroup | 4.13 |
| `SK_SKB` | `struct __sk_buff` | `sk_skb/stream_parser`, `sk_skb/stream_verdict` | sockmap / sockhash | 4.14 |
| `SK_MSG` | `struct sk_msg_md` | `sk_msg` | sockmap / sockhash | 4.17 |
| `CGROUP_SOCK_ADDR` | `struct bpf_sock_addr` | `cgroup/connect4`, `cgroup/bind6`, `cgroup/sendmsg4`… | cgroup | 4.17 |

## Program types (2/4): networking, continued {.xdense .tight}

| `BPF_PROG_TYPE_*` | Context (`ctx`) | libbpf `SEC()` | Attached with | Since |
|---|---|---|---|---|
| `LWT_SEG6LOCAL` | `struct __sk_buff` | `lwt_seg6local` | SRv6 `End.BPF` route | 4.18 |
| `SK_REUSEPORT` | `struct sk_reuseport_md` | `sk_reuseport`, `sk_reuseport/migrate` | `SO_ATTACH_REUSEPORT_EBPF` | 4.19 |
| `FLOW_DISSECTOR` | `struct __sk_buff` (`flow_keys`) | `flow_dissector` | network namespace | 4.20 |
| `CGROUP_SOCKOPT` | `struct bpf_sockopt` | `cgroup/getsockopt`, `cgroup/setsockopt` | cgroup | 5.3 |
| `SK_LOOKUP` | `struct bpf_sk_lookup` | `sk_lookup` | netns link | 5.9 |
| `NETFILTER` | `struct bpf_nf_ctx` | `netfilter` | netfilter link (hook + priority) | 6.4 |

## Program types (3/4): tracing and observability {.xdense .tight}

| `BPF_PROG_TYPE_*` | Context (`ctx`) | libbpf `SEC()` | Attached with | Since |
|---|---|---|---|---|
| `KPROBE` | `struct pt_regs` (`PT_REGS_PARM1()`, `BPF_KPROBE()`) | `kprobe/`, `kretprobe/`, `ksyscall/`, `kprobe.multi/`, `uprobe/`, `uretprobe/`, `usdt/` | perf_event (legacy) or link; multi-probes via fprobe link | 4.1 |
| `TRACEPOINT` | record struct `trace_event_raw_<name>` (from `vmlinux.h`) | `tp/<cat>/<name>`, `tracepoint/…` | perf_event | 4.7 |
| `PERF_EVENT` | `struct bpf_perf_event_data` | `perf_event` | `perf_event_open()` (sampling, HW counters) | 4.9 |
| `RAW_TRACEPOINT` | `struct bpf_raw_tracepoint_args` (`u64 args[]`) | `raw_tp/<name>` | raw tracepoint link | 4.17 |
| `RAW_TRACEPOINT_WRITABLE` | idem, may write the tracepoint buffer | `raw_tp.w/` | raw tracepoint link | 5.2 |
| `TRACING` | BTF-typed arguments (`u64 *ctx`, `BPF_PROG()` macro) | `fentry/`, `fexit/`, `fmod_ret/`, `tp_btf/`, `iter/` | BPF trampoline link; iterator link | 5.5 |
| `EXT` | arguments of the replaced function | `freplace/` | replaces a global function of another BPF program | 5.6 |
| `LSM` | BTF-typed arguments of the LSM hook | `lsm/<hook>`, `lsm.s/`, `lsm_cgroup/` | LSM link (needs `lsm=…,bpf`) | 5.7 |

::: tip
`TRACING` with `fentry`/`fexit` is the **modern default** for kernel-function tracing on BTF kernels: typed arguments, no `pt_regs`, lower overhead than kprobes. `fexit` sees **both** the arguments and the return value.
:::

## Program types (4/4): cgroups, extensibility, special {.xdense .tight}

| `BPF_PROG_TYPE_*` | Context (`ctx`) | libbpf `SEC()` | Attached with | Since |
|---|---|---|---|---|
| `CGROUP_DEVICE` | `struct bpf_cgroup_dev_ctx` | `cgroup/dev` | cgroup (device controller of cgroup v2) | 4.15 |
| `LIRC_MODE2` | `unsigned int *sample` | `lirc_mode2` | `/dev/lircN` FD | 4.18 |
| `CGROUP_SYSCTL` | `struct bpf_sysctl` | `cgroup/sysctl` | cgroup | 5.2 |
| `STRUCT_OPS` | arguments of the kernel callback | `struct_ops/<op>`, `struct_ops.s/` | `SEC(".struct_ops.link")` map → link | 5.6 |
| `SYSCALL` | user-defined struct | `syscall` | not attached: run with `BPF_PROG_RUN` (light skeletons, loaders) | 5.15 |

- **struct_ops** implements a **kernel interface in BPF**:
  - TCP congestion control (`tcp_congestion_ops`, e.g. `bpf_cubic`, `bpf_dctcp`) since 5.6
  - **sched_ext** (`sched_ext_ops`): full CPU schedulers in BPF, merged in **6.12**
  - HID-BPF (input devices) and Qdisc in BPF
- **Sleepable** variants (`.s` suffix: `lsm.s`, `fentry.s`, `uprobe.s`, `iter.s`, `tp_btf.s`…) may **block**: they can call `bpf_copy_from_user()` and read user memory that is paged out. Since 5.10
- `SEC()` names ending in `+` in libbpf mean "**followed by an attach target**", e.g. `kprobe/do_unlinkat`, `fentry/tcp_connect`

## libbpf SEC() catalog (1/3): tracing {.xdense .tight .code}

| `SEC()` | Example | Auto-attach target |
|---|---|---|
| `kprobe/FUNC[+OFF]`, `kretprobe/FUNC` | `SEC("kprobe/do_unlinkat")` | kernel function (entry / return) |
| `kprobe.multi/PATTERN`, `kretprobe.multi/…` | `SEC("kprobe.multi/tcp_*")` | many functions, one link (5.18+) |
| `kprobe.session/PATTERN` | entry **and** return in one program (6.10+) | `bpf_session_is_return()` |
| `ksyscall/NAME`, `kretsyscall/NAME` | `SEC("ksyscall/openat")` | syscall, arch-independent (`__x64_sys_` prefix handled) |
| `uprobe/PATH:FUNC[+OFF]`, `uretprobe/…` | `SEC("uprobe//usr/lib/x86_64-linux-gnu/libc.so.6:malloc")` | user function |
| `uprobe.multi/PATH:PATTERN` | `SEC("uprobe.multi//usr/bin/bash:read*")` | many user functions (6.6+) |
| `usdt/PATH:PROVIDER:NAME` | `SEC("usdt/./app:myapp:request")` | USDT static marker (`BPF_USDT()` macro) |
| `tp/CAT/NAME`, `tracepoint/CAT/NAME` | `SEC("tp/syscalls/sys_enter_openat")` | static tracepoint |
| `raw_tp/NAME`, `raw_tracepoint/NAME` | `SEC("raw_tp/sched_switch")` | raw tracepoint |
| `tp_btf/NAME` | `SEC("tp_btf/sched_switch")` | raw tracepoint with BTF-typed args |
| `fentry/FUNC`, `fexit/FUNC`, `fmod_ret/FUNC` | `SEC("fexit/vfs_read")` | BPF trampoline (5.5+) |
| `freplace/FUNC` | `SEC("freplace/handle_pkt")` | function of another BPF program |
| `lsm/HOOK`, `lsm.s/HOOK`, `lsm_cgroup/HOOK` | `SEC("lsm/file_open")` | LSM hook |
| `iter/TYPE`, `iter.s/TYPE` | `SEC("iter/task")` | BPF iterator (`task`, `task_file`, `tcp`, `bpf_map_elem`…) |
| `perf_event` | `SEC("perf_event")` | none: attach to a `perf_event_open()` FD |

## libbpf SEC() catalog (2/3): networking {.xdense .tight}

| `SEC()` | Program type / attach type | Notes |
|---|---|---|
| `xdp`, `xdp.frags` | `XDP` / `BPF_XDP` | `.frags`: multi-buffer (jumbo frames, `BPF_F_XDP_HAS_FRAGS`) |
| `xdp/devmap`, `xdp/cpumap` | `XDP` / `BPF_XDP_DEVMAP`, `BPF_XDP_CPUMAP` | second program run after a redirect |
| `tcx/ingress`, `tcx/egress` | `SCHED_CLS` / `BPF_TCX_*` | link-based tc, no qdisc needed (6.6+); `tc/ingress`, `tc/egress` are aliases |
| `tc`, `classifier`, `action` | `SCHED_CLS`, `SCHED_ACT` | **legacy**: attach with `tc filter` or `bpf_tc_attach()` |
| `netkit/primary`, `netkit/peer` | `SCHED_CLS` / `BPF_NETKIT_*` | programmable veth replacement for containers (6.7+) |
| `netfilter` | `NETFILTER` / `BPF_NETFILTER` | netfilter hook + priority given at link creation (6.4+) |
| `socket` | `SOCKET_FILTER` | `setsockopt(SO_ATTACH_BPF)` |
| `sk_skb/stream_parser`, `sk_skb/stream_verdict`, `sk_skb/verdict` | `SK_SKB` | sockmap TCP stream redirection |
| `sk_msg` | `SK_MSG` | `sendmsg()` verdict on sockmap sockets |
| `sockops` | `SOCK_OPS` | TCP events: connect, established, RTO, header options |
| `sk_lookup` | `SK_LOOKUP` | choose the listening socket for a new connection |
| `sk_reuseport`, `sk_reuseport/migrate` | `SK_REUSEPORT` | load balancing inside a `SO_REUSEPORT` group |
| `flow_dissector` | `FLOW_DISSECTOR` | replace the kernel flow dissector in a netns |
| `lwt_in`, `lwt_out`, `lwt_xmit`, `lwt_seg6local` | `LWT_*` | per-route programs (`ip route … encap bpf`) |

## libbpf SEC() catalog (3/3): cgroups and others {.xdense .tight}

| `SEC()` | Attach type | Runs on |
|---|---|---|
| `cgroup_skb/ingress`, `cgroup_skb/egress` | `BPF_CGROUP_INET_INGRESS` / `EGRESS` | every packet of a cgroup's sockets (return 1 = allow, 0 = drop) |
| `cgroup/sock_create`, `cgroup/sock_release` | `BPF_CGROUP_INET_SOCK_CREATE` / `RELEASE` | `socket()` / close |
| `cgroup/post_bind4`, `cgroup/post_bind6` | `BPF_CGROUP_INET{4,6}_POST_BIND` | after `bind()` |
| `cgroup/bind4`, `cgroup/bind6` | `BPF_CGROUP_INET{4,6}_BIND` | `bind()`: rewrite or deny |
| `cgroup/connect4`, `connect6`, `connect_unix` | `BPF_CGROUP_*_CONNECT` | `connect()`: transparent service load balancing (Cilium) |
| `cgroup/sendmsg4`, `sendmsg6`, `sendmsg_unix`, `recvmsg4`, `recvmsg6`, `recvmsg_unix` | `BPF_CGROUP_UDP*_SENDMSG` / `RECVMSG`, `UNIX_*` | unconnected UDP / Unix sockets |
| `cgroup/getpeername4/6/_unix`, `cgroup/getsockname4/6/_unix` | `BPF_CGROUP_*_GETPEERNAME` / `GETSOCKNAME` | address translation seen by the app |
| `cgroup/getsockopt`, `cgroup/setsockopt` | `BPF_CGROUP_GETSOCKOPT` / `SETSOCKOPT` | socket options |
| `cgroup/sysctl` | `BPF_CGROUP_SYSCTL` | `/proc/sys` reads and writes |
| `cgroup/dev` | `BPF_CGROUP_DEVICE` | device access (cgroup v2 device controller, used by container runtimes) |
| `struct_ops/OP`, `struct_ops.s/OP` | — | members of a `SEC(".struct_ops")` / `SEC(".struct_ops.link")` map |
| `syscall` | — | run with `bpf_prog_test_run_opts()` |
| `lirc_mode2` | `BPF_LIRC_MODE2` | IR remote-control decoding |

::: credit
Source: `section_defs[]` in libbpf `src/libbpf.c` — <https://github.com/libbpf/libbpf> and <https://docs.kernel.org/bpf/libbpf/program_types.html>
:::

## Choosing a tracing attach point {.xdense .tight}

| Mechanism | Probes | Argument access | Stability | Cost per event | Since |
|---|---|---|---|---|---|
| **kprobe / kretprobe** | almost any non-inlined kernel function | `pt_regs` registers, `BPF_KPROBE()` | **none**: internal functions change, get inlined or renamed | low (ftrace-based on most functions, breakpoint otherwise) | 4.1 |
| **kprobe.multi** | thousands of functions in one link (fprobe) | `pt_regs`; `bpf_get_func_ip()` | none | lower attach time than N kprobes | 5.18 |
| **fentry / fexit** | kernel functions with BTF | typed args; `fexit` also gets the return value | none (internal functions) | **lowest** (direct call via trampoline) | 5.5 (x86-64) |
| **tracepoint** | static `TRACE_EVENT()` points | record struct from `vmlinux.h` or the `format` file | **stable-ish**: maintained, rarely changed | low | 4.7 |
| **raw_tp** | same tracepoints, raw args | `u64 args[]`, no record copy | stable-ish | lower than tracepoint | 4.17 |
| **tp_btf** | same tracepoints, BTF-typed args | typed pointers, direct reads | stable-ish | lowest of the tracepoints | 5.5 |
| **uprobe / uretprobe** (`uprobe.multi`: 6.6) | any user function or offset | `pt_regs`, `BPF_UPROBE()` | depends on the binary (symbols, versions) | **high**: a trap into the kernel per hit (µs range) | 4.3 |
| **USDT** | static markers in the app (`sys/sdt.h`) | `BPF_USDT()` args (ELF note) | **stable**: the app's own contract | like a uprobe | libbpf ≥ 0.8 |
| **perf_event** | timers, PMU counters, sampling | `bpf_perf_event_data` | stable | proportional to the sampling frequency | 4.9 |

::: tip
Prefer **tracepoint / tp_btf** (stable) → **fentry/fexit** (fast, typed) → **kprobe** (last resort). User space: **USDT**, else uprobes.
:::

## Map types (1/3): generic storage {.xdense .tight}

| `BPF_MAP_TYPE_*` | Semantics | Key → value | Since |
|---|---|---|---|
| `HASH` | hash table, preallocated by default | any → any | 3.19 |
| `ARRAY` | fixed-size array, all entries exist and are zeroed, **no delete** | `u32` index → any | 3.19 |
| `PERCPU_HASH`, `PERCPU_ARRAY` | one value **per CPU**: lock-free counters; user space reads `nr_cpus` values | as above | 4.6 |
| `LRU_HASH`, `LRU_PERCPU_HASH` | hash that **evicts** least recently used entries when full | any → any | 4.10 |
| `LPM_TRIE` | longest-prefix match (IP routing / CIDR lookups), needs `BPF_F_NO_PREALLOC` | `struct { u32 prefixlen; u8 data[]; }` → any | 4.11 |
| `QUEUE`, `STACK` | FIFO / LIFO, `bpf_map_push_elem()`, `pop`, `peek` | no key → value | 4.20 |
| `BLOOM_FILTER` | probabilistic membership test (no false negatives) | no key → value | 5.16 |
| `ARENA` | **sparse shared memory** between BPF and user space (`mmap()`), pointers valid on both sides | pages | 6.9 |
| `RHASH` | resizable hash table (`nelem_hint`) | any → any | newest UAPI |

::: tip
Per-CPU maps avoid atomic operations and cache-line bouncing: sum the per-CPU values in user space. For a shared counter in a normal map, use `__sync_fetch_and_add()` (atomic) — `*val += 1` is **not** atomic.
:::

## Map types (2/3): events, programs, references {.xdense .tight}

| `BPF_MAP_TYPE_*` | Semantics | Since |
|---|---|---|
| `PERF_EVENT_ARRAY` | per-CPU **perf buffers**: `bpf_perf_event_output()` to user space; also reads PMU counters | 4.3 |
| `RINGBUF` | **MPSC ring buffer** shared by all CPUs: `bpf_ringbuf_reserve/submit/output()` | 5.8 |
| `USER_RINGBUF` | ring buffer written by **user space**, drained by BPF with `bpf_user_ringbuf_drain()` | 6.1 |
| `STACK_TRACE` | stack IDs → arrays of instruction pointers (`bpf_get_stackid()`) | 4.6 |
| `PROG_ARRAY` | program FDs for **tail calls** (`bpf_tail_call()`) | 4.2 |
| `ARRAY_OF_MAPS`, `HASH_OF_MAPS` | **maps in maps**: the value is an inner map | 4.12 |
| `CGROUP_ARRAY` | cgroup FDs for `bpf_skb_under_cgroup()` / `bpf_current_task_under_cgroup()` | 4.8 |
| `DEVMAP`, `DEVMAP_HASH` | net devices: XDP **redirect** target (`bpf_redirect_map()`) | 4.14, 5.4 |
| `CPUMAP` | XDP redirect to **another CPU** (RSS in software) | 4.15 |
| `XSKMAP` | **AF_XDP** sockets: XDP redirect to user space, zero-copy | 4.18 |
| `SOCKMAP`, `SOCKHASH` | sockets for `sk_msg` / `sk_skb` redirection (socket splicing) | 4.14, 4.18 |
| `REUSEPORT_SOCKARRAY` | sockets of a `SO_REUSEPORT` group | 4.19 |
| `STRUCT_OPS` | holds a `struct_ops` implementation (TCP CC, sched_ext) | 5.6 |
| `INSN_ARRAY` | instruction offsets for jump tables (newest UAPI) | recent |

## Map types (3/3): local storage {.dense .tight}

| `BPF_MAP_TYPE_*` | Attached to | Helpers / kfuncs | Since |
|---|---|---|---|
| `CGROUP_STORAGE`, `PERCPU_CGROUP_STORAGE` | (cgroup, attach type) of a program | `bpf_get_local_storage()` | 4.19, 4.20 |
| `SK_STORAGE` | a **socket** | `bpf_sk_storage_get()` / `_delete()` | 5.2 |
| `INODE_STORAGE` | an **inode** (BPF LSM) | `bpf_inode_storage_get()` / `_delete()` | 5.10 |
| `TASK_STORAGE` | a **task** (`task_struct`) | `bpf_task_storage_get()` / `_delete()` | 5.11 |
| `CGRP_STORAGE` | a **cgroup** (replaces the old cgroup storage) | `bpf_cgrp_storage_get()` / `_delete()` | 6.2 |

- **Local storage** = data that lives **with a kernel object** and is freed with it: no need to key a hash map by PID or socket cookie and clean it up yourself
- Declared with `BPF_F_NO_PREALLOC`, `max_entries = 0`, an `int` key, and created on first `…_get(…, BPF_LOCAL_STORAGE_GET_F_CREATE)`
- Typical uses: per-connection state (Cilium, sockops), per-process security labels (LSM), per-cgroup statistics

## Map creation flags {.xdense .tight}

| Flag | Meaning |
|---|---|
| `BPF_F_NO_PREALLOC` | allocate elements on demand (hash maps); **required** for LPM trie and local storage |
| `BPF_F_NO_COMMON_LRU` | one LRU list per CPU in `LRU_*HASH` maps: scales better, but eviction is per CPU |
| `BPF_F_NUMA_NODE` | allocate on the NUMA node given in `numa_node` |
| `BPF_F_RDONLY` / `BPF_F_WRONLY` | access rights **from the syscall side** (user space) |
| `BPF_F_RDONLY_PROG` / `BPF_F_WRONLY_PROG` | access rights **from the BPF program side** (`.rodata` is `RDONLY_PROG`) |
| `BPF_F_MMAPABLE` | the array can be `mmap()`ed by user space (global data, `bss` of skeletons) |
| `BPF_F_STACK_BUILD_ID` | stack maps store `build_id + offset` instead of addresses (symbolize off-host) |
| `BPF_F_ZERO_SEED` | zero hash seed: **testing only** |
| `BPF_F_CLONE` | clone socket storage to a newly accepted socket |
| `BPF_F_PRESERVE_ELEMS` | keep perf event array entries when the creating FD is closed |
| `BPF_F_INNER_MAP` | inner map template with a dynamic `max_entries` |
| `BPF_F_LINK` | `struct_ops` map registered and unregistered through a `bpf_link` |
| `BPF_F_TOKEN_FD` | the command carries a **BPF token** FD (delegation) |
| `BPF_F_SEGV_ON_FAULT`, `BPF_F_NO_USER_CONV` | arena: SIGSEGV instead of allocating on user fault; no pointer translation |
| `BPF_F_RB_OVERWRITE` | ring buffer **overwrite** mode (newest UAPI) |

Update flags (`bpf_map_update_elem()`): `BPF_ANY` (create or update), `BPF_NOEXIST` (create only), `BPF_EXIST` (update only), `BPF_F_LOCK` (update under the value's `struct bpf_spin_lock`, 5.1).

## Declaring maps with BTF (libbpf) {.code}

```c
struct {
    __uint(type, BPF_MAP_TYPE_LRU_HASH);
    __uint(max_entries, 65536);
    __type(key, struct flow_key);          /* key/value types recorded in BTF:   */
    __type(value, struct flow_stats);      /* bpftool map dump prints them typed */
    __uint(map_flags, BPF_F_NO_COMMON_LRU);
    __uint(pinning, LIBBPF_PIN_BY_NAME);   /* reuse /sys/fs/bpf/flows if present */
} flows SEC(".maps");

/* map in map: the inner map is a template */
struct inner { __uint(type, BPF_MAP_TYPE_ARRAY); __uint(max_entries, 16);
               __type(key, __u32); __type(value, __u64); };
struct {
    __uint(type, BPF_MAP_TYPE_HASH_OF_MAPS);
    __uint(max_entries, 128);
    __type(key, __u32);                     /* e.g. tenant ID */
    __array(values, struct inner);
} tenants SEC(".maps");
```

- `pinning = LIBBPF_PIN_BY_NAME` pins under `/sys/fs/bpf/<name>` (or `pin_root_path`) and **reuses** an existing compatible map: state survives a program reload
- Maps in maps let user space **swap a whole table atomically** (build the new inner map, then update one outer slot)

## Ring buffer vs. perf buffer {.dense .tight}

| | `BPF_MAP_TYPE_PERF_EVENT_ARRAY` (perf buffer) | `BPF_MAP_TYPE_RINGBUF` (ring buffer) |
|---|---|---|
| Kernel | 4.3 | **5.8** |
| Layout | **one buffer per CPU** | **one buffer shared** by all CPUs (MPSC) |
| Event order | per CPU only: user space must re-sort | **global order** of submission |
| Memory | `nr_cpus × size`, sized for the worst CPU | one buffer, sized for the total rate |
| API (BPF side) | `bpf_perf_event_output(ctx, &map, BPF_F_CURRENT_CPU, &data, size)` — data is **copied** | `bpf_ringbuf_reserve()` + `bpf_ringbuf_submit()` / `discard()` — **zero copy**, or `bpf_ringbuf_output()` |
| API (user side) | `perf_buffer__new()`, `perf_buffer__poll()` | `ring_buffer__new()`, `ring_buffer__poll()`, `ring_buffer__consume()` |
| Notification | per event or every N events (`wakeup_events`) | adjustable per submit: `BPF_RB_NO_WAKEUP`, `BPF_RB_FORCE_WAKEUP` |
| Lost events | counted per CPU (lost callback) | `reserve` returns `NULL`: the program decides and can count drops |

::: tip
Use the **ring buffer** on any kernel ≥ 5.8. Keep the perf buffer for old kernels or when you need per-CPU isolation. For variable-size records, `bpf_ringbuf_reserve_dynptr()` (5.19) avoids a fixed maximum size.
:::

## Global data and configuration {.code}

```c
/* compiled into special ELF sections, each one becomes an ARRAY map (5.2+) */
const volatile __u32 target_pid = 0;  /* .rodata : set by user space BEFORE load,   */
                                       /*           frozen, constant for the verifier */
__u64 events_seen = 0;                 /* .data   : initialized, read/write          */
__u64 drops;                           /* .bss    : zeroed, read/write, mmap()able    */

extern int LINUX_KERNEL_VERSION __kconfig;          /* filled by libbpf at load time */
extern bool CONFIG_BPF_LSM __kconfig __weak;        /* from /proc/config.gz or /boot  */
extern const void bpf_prog_active __ksym;           /* kernel variable, via BTF       */
extern struct task_struct *bpf_task_from_pid(s32 pid) __ksym __weak;  /* a kfunc     */

SEC("tp/sched/sched_process_exec")
int on_exec(void *ctx)
{
    if (target_pid && (bpf_get_current_pid_tgid() >> 32) != target_pid)
        return 0;                    /* dead code eliminated when target_pid == 0 */
    __sync_fetch_and_add(&events_seen, 1);
    return 0;
}
```

- User space: `skel->rodata->target_pid = 42;` **between** `__open()` and `__load()`; `skel->bss->drops` is read directly through `mmap()`, without a syscall
- `__weak` + `bpf_ksym_exists()` / `bpf_core_*_exists()`: one object file adapts to kernels with and without a feature

## Helper functions: what they are {.dense}

- **Helpers** are kernel functions with a **stable ABI**, called with `call imm` where `imm` is the helper **ID** (`BPF_FUNC_map_lookup_elem` = 1)
- Declared in `bpf_helper_defs.h` (generated by libbpf from `bpf.h`), e.g.
  `static void *(*bpf_map_lookup_elem)(void *map, const void *key) = (void *) 1;`
- The UAPI lists **211 helpers** today (IDs 1–211), each documented in `bpf.h` and in `man 7 bpf-helpers`
- **Availability depends on the program type**: a networking program cannot call `bpf_get_current_task()`, a kprobe cannot call `bpf_redirect()`. Check with `bpftool feature probe` (section "helpers supported for program type …")
- Some helpers are **GPL-only**: the program must declare `char LICENSE[] SEC("license") = "GPL";` (or a compatible license), e.g. `bpf_probe_read_kernel()`, `bpf_trace_printk()`, `bpf_get_stack()`
- **The helper list is frozen**: new kernel functionality is exposed as **kfuncs** (later in this section), which are not part of the stable UAPI

## Helper catalog (1/3): maps, time, process, output {.xdense .tight .code}

| Helper | Purpose |
|---|---|
| `bpf_map_lookup_elem(map, key)` | pointer to the value, or `NULL` — **must** be checked |
| `bpf_map_update_elem(map, key, val, flags)` / `bpf_map_delete_elem()` | write / delete |
| `bpf_map_push_elem()`, `pop_elem()`, `peek_elem()`; `bpf_map_lookup_percpu_elem()` | queue and stack maps; another CPU's value |
| `bpf_for_each_map_elem(map, cb, ctx, flags)` | iterate a map with a callback |
| `bpf_spin_lock()` / `bpf_spin_unlock()` | lock embedded in a map value |
| `bpf_ktime_get_ns()`, `bpf_ktime_get_boot_ns()`, `bpf_ktime_get_coarse_ns()`, `bpf_ktime_get_tai_ns()`, `bpf_jiffies64()` | clocks (monotonic, incl. suspend, coarse, TAI) |
| `bpf_get_current_pid_tgid()` | `tgid << 32 \| pid` (user-space PID is the **tgid**) |
| `bpf_get_current_uid_gid()`, `bpf_get_current_comm(buf, size)` | credentials, command name |
| `bpf_get_current_task()`, `bpf_get_current_task_btf()` | `struct task_struct *` (raw / BTF-typed) |
| `bpf_get_current_cgroup_id()`, `bpf_get_current_ancestor_cgroup_id()` | cgroup v2 ID |
| `bpf_get_ns_current_pid_tgid(dev, ino, …)` | PID as seen **inside a PID namespace** (containers) |
| `bpf_get_smp_processor_id()`, `bpf_get_numa_node_id()`, `bpf_get_prandom_u32()` | CPU, node, random |
| `bpf_ringbuf_output()`, `bpf_ringbuf_reserve()`, `bpf_ringbuf_submit()`, `bpf_ringbuf_discard()`, `bpf_ringbuf_query()` | ring buffer |
| `bpf_perf_event_output()` | perf buffer |
| `bpf_printk()` (`bpf_trace_printk()`, `bpf_trace_vprintk()`), `bpf_snprintf()`, `bpf_seq_printf()` | debug output to `trace_pipe` (**not** for production), formatting, iterator output |
| `bpf_tail_call(ctx, prog_array, index)` | jump to another program (does not return) |
| `bpf_loop(nr, cb, ctx, flags)` | up to 8 M iterations of a callback, verified once (5.17) |
| `bpf_timer_init()`, `bpf_timer_set_callback()`, `bpf_timer_start()`, `bpf_timer_cancel()` | kernel timers stored in map values (5.15) |

## Helper catalog (2/3): tracing and security {.xdense .tight .code}

| Helper | Purpose |
|---|---|
| `bpf_probe_read_kernel(dst, size, src)`, `bpf_probe_read_kernel_str()` | safe read of kernel memory (fault → zeroed + error) |
| `bpf_probe_read_user(dst, size, src)`, `bpf_probe_read_user_str()` | safe read of **user** memory (may fail if paged out) |
| `bpf_copy_from_user()`, `bpf_copy_from_user_task()` | **sleepable** programs only: may fault pages in |
| `bpf_probe_read()`, `bpf_probe_read_str()` | **legacy**, ambiguous address space: avoid |
| `bpf_get_stackid(ctx, map, flags)`, `bpf_get_stack()`, `bpf_get_task_stack()` | kernel / user stack traces |
| `bpf_get_func_ip()`, `bpf_get_func_arg()`, `bpf_get_func_ret()`, `bpf_get_func_arg_cnt()` | in fentry/fexit/kprobe: address, args, return value |
| `bpf_get_attach_cookie()` | the 64-bit cookie given at attach time (one program, many probes) |
| `bpf_override_return(regs, rc)` | error injection on `ALLOW_ERROR_INJECTION` functions (needs `CONFIG_BPF_KPROBE_OVERRIDE`) |
| `bpf_send_signal()`, `bpf_send_signal_thread()` | signal the current process / thread (e.g. `SIGKILL` from LSM/tracing) |
| `bpf_probe_write_user()` | write user memory: **dangerous**, logs a warning, blocked by lockdown |
| `bpf_d_path(path, buf, size)` | full path of a `struct path` (allowed on selected hooks) |
| `bpf_task_storage_get()`, `bpf_inode_storage_get()`, `bpf_cgrp_storage_get()` (+ `_delete`) | local storage |
| `bpf_ima_inode_hash()`, `bpf_ima_file_hash()` | IMA file hashes (integrity) from LSM programs |
| `bpf_bprm_opts_set()` | set `exec` options from LSM (e.g. secure exec) |
| `bpf_find_vma(task, addr, cb, …)` | look up a VMA of a task (symbolization) |
| `bpf_read_branch_records()`, `bpf_get_branch_snapshot()` | LBR branch records (perf / profiling) |
| `bpf_per_cpu_ptr()`, `bpf_this_cpu_ptr()` | access kernel per-CPU variables (`__ksym`) |
| `bpf_kptr_xchg()` | swap a referenced kernel pointer stored in a map |

## Helper catalog (3/3): networking {.xdense .tight .code}

| Helper | Purpose |
|---|---|
| `bpf_redirect(ifindex, flags)`, `bpf_redirect_map(map, key, flags)` | XDP/tc: send the packet to a device, CPU or AF_XDP socket |
| `bpf_redirect_neigh()`, `bpf_redirect_peer()` | tc: redirect with neighbor resolution / into a veth peer's netns (fast path for containers) |
| `bpf_clone_redirect()` | tc: send a **copy** of the packet |
| `bpf_xdp_adjust_head()`, `bpf_xdp_adjust_tail()`, `bpf_xdp_adjust_meta()` | XDP: grow/shrink the packet, metadata area |
| `bpf_skb_load_bytes()`, `bpf_skb_store_bytes()`, `bpf_skb_pull_data()` | tc: read/write packet data (non-linear skbs) |
| `bpf_l3_csum_replace()`, `bpf_l4_csum_replace()`, `bpf_csum_diff()` | incremental checksum updates after rewriting headers |
| `bpf_skb_adjust_room()`, `bpf_skb_change_head()`, `bpf_skb_change_tail()`, `bpf_skb_change_proto()` | encap/decap, IPv4↔IPv6 (NAT64) |
| `bpf_skb_vlan_push()`, `bpf_skb_vlan_pop()` | VLAN tags |
| `bpf_skb_get_tunnel_key()`, `bpf_skb_set_tunnel_key()` | metadata of collect-md tunnels (VXLAN, Geneve) |
| `bpf_fib_lookup(ctx, params, size, flags)` | **kernel routing table + neighbor** lookup from XDP/tc (software router) |
| `bpf_check_mtu()` | MTU check before a redirect |
| `bpf_sk_lookup_tcp()`, `bpf_sk_lookup_udp()`, `bpf_skc_lookup_tcp()`, `bpf_sk_release()` | find a socket (acquire / release reference) |
| `bpf_sk_assign()` | tc / sk_lookup: steer to a given socket (transparent proxy) |
| `bpf_tcp_gen_syncookie()`, `bpf_tcp_check_syncookie()` | SYN-cookie in XDP (SYN flood mitigation) |
| `bpf_get_socket_cookie()`, `bpf_get_netns_cookie()` | stable IDs for sockets / network namespaces |
| `bpf_setsockopt()`, `bpf_getsockopt()`, `bpf_sock_ops_cb_flags_set()` | sockops / cgroup: tune TCP |
| `bpf_msg_redirect_map()`, `bpf_sk_redirect_map()` (+ `_hash` variants) | sockmap redirection |
| `bpf_xdp_load_bytes()`, `bpf_xdp_store_bytes()`, `bpf_xdp_get_buff_len()` | multi-buffer XDP |

## kfuncs: the kernel's extensible API {.dense}

::: columns
::: column
- A **kfunc** is an ordinary kernel function **exported to BPF through BTF** (5.13+), not a numbered helper
- Declared in the BPF program as an `extern … __ksym`; libbpf resolves it against `vmlinux` / module BTF at load time
- **No ABI guarantee**: kfuncs can change or disappear between kernel versions (documented in `Documentation/bpf/kfuncs.rst`, with a deprecation process)
- Allowed per program type, registered by kernel subsystems and **modules**
- Use `__weak` + `bpf_ksym_exists(kfunc)` to stay portable
:::
::: column
**Annotations (`KF_*` flags)** the verifier enforces:

| Flag | Meaning |
|---|---|
| `KF_ACQUIRE` | returns a **referenced** pointer: must be released |
| `KF_RELEASE` | releases a reference |
| `KF_RET_NULL` | may return `NULL`: check it |
| `KF_TRUSTED_ARGS` | arguments must be trusted (refcounted / BTF) pointers |
| `KF_SLEEPABLE` | only in sleepable programs |
| `KF_DESTRUCTIVE` | can harm the system (e.g. `crash_kexec`): `CAP_SYS_BOOT` |
| `KF_RCU` | accepts RCU-protected pointers |
| `KF_ITER_NEW` / `NEXT` / `DESTROY` | open-coded iterator constructor / step / destructor |
:::
:::

## Important kfunc families {.xdense .tight .code}

| Family | kfuncs | Since |
|---|---|---|
| **Task / cgroup references** | `bpf_task_from_pid()`, `bpf_task_acquire()`, `bpf_task_release()`, `bpf_cgroup_from_id()`, `bpf_cgroup_acquire()`, `bpf_cgroup_release()` | 6.2 |
| **RCU** | `bpf_rcu_read_lock()`, `bpf_rcu_read_unlock()` | 6.2 |
| **Allocated objects** | `bpf_obj_new(type)`, `bpf_obj_drop()`, `bpf_refcount_acquire()` | 6.2 |
| **Data structures** | `bpf_list_push_front/back()`, `bpf_list_pop_front/back()`, `bpf_rbtree_add()`, `bpf_rbtree_remove()`, `bpf_rbtree_first()` | 6.2–6.3 |
| **Dynamic pointers** | `bpf_dynptr_from_skb()`, `bpf_dynptr_from_xdp()`, `bpf_dynptr_slice()`, `bpf_dynptr_slice_rdwr()`, `bpf_dynptr_adjust()` | 6.3+ |
| **Open-coded iterators** | `bpf_iter_num_new/next/destroy()` (macros `bpf_for()`, `bpf_repeat()`), `bpf_iter_task_*`, `bpf_iter_css_*`, `bpf_iter_task_vma_*` | 6.4+ |
| **Exceptions** | `bpf_throw(cookie)` | 6.7 |
| **Arena** | `bpf_arena_alloc_pages()`, `bpf_arena_free_pages()` | 6.9 |
| **Networking** | `bpf_xdp_metadata_rx_timestamp/hash()`, `bpf_skb_ct_lookup()`, `bpf_xdp_ct_lookup()`, `bpf_sock_destroy()` | 6.0–6.5 |
| **Crypto, files, misc** | `bpf_crypto_encrypt/decrypt()`, `bpf_get_file_xattr()`, `bpf_path_d_path()`, `bpf_copy_from_user_str()`, string kfuncs | 6.8+ |


## kfunc example: acquire and release {.code}

```c
extern struct task_struct *bpf_task_from_pid(s32 pid) __ksym;   /* KF_ACQUIRE | KF_RET_NULL */
extern void bpf_task_release(struct task_struct *p) __ksym;      /* KF_RELEASE */

struct task_struct *t = bpf_task_from_pid(target_pid);
if (!t) return 0;                        /* KF_RET_NULL: NULL check required        */
bpf_printk("prio %d", t->prio);          /* trusted BTF pointer: direct field read  */
bpf_task_release(t);                     /* missing -> "Unreleased reference" error */
```

- The verifier tracks the **reference** returned by an `KF_ACQUIRE` kfunc: every path must release it, and it cannot be stored in a map except with `bpf_kptr_xchg()` into a `__kptr` field
- Without the `NULL` check the program is rejected (`KF_RET_NULL`)
- Kernel side, the kfunc set is registered with `register_btf_kfunc_id_set()` for given program types

## BPF ISA quick reference (1/2) {.xdense}

::: columns
::: column
**Registers** (64-bit)

| Register | Role |
|---|---|
| `R0` | return value of helpers / of the program |
| `R1`–`R5` | function arguments (`R1` = `ctx` at entry), **clobbered** by calls |
| `R6`–`R9` | callee-saved |
| `R10` | **read-only** frame pointer, stack of **512 bytes** |

**Instruction encoding**: 64 bits — `opcode:8 | dst:4 | src:4 | offset:16 | imm:32`; `lddw` (64-bit immediate, map pointers) uses **two** slots
:::
::: column
**Instruction classes**

| Class | Content |
|---|---|
| `LD` / `LDX` | load immediate 64-bit, load from memory (`*(u8/16/32/64 *)(src + off)`) |
| `ST` / `STX` | store immediate / register; `STX` + `ATOMIC` mode for atomics |
| `ALU` / `ALU64` | 32-bit / 64-bit arithmetic: `ADD SUB MUL DIV MOD OR AND XOR LSH RSH ARSH NEG MOV END` |
| `JMP` / `JMP32` | `JA JEQ JNE JGT JGE JLT JLE JSGT JSGE JSLT JSLE JSET CALL EXIT`; `JMP32` compares 32-bit halves |

Standardized by the IETF BPF working group: **RFC 9669** — <https://www.rfc-editor.org/rfc/rfc9669>
:::
:::

## BPF ISA quick reference (2/2): CPU versions and atomics {.xdense .tight}

| `-mcpu` | Adds | Kernel |
|---|---|---|
| `v1` | base ISA | 3.18 |
| `v2` | unsigned "less than" jumps `JLT`, `JLE`, `JSLT`, `JSLE` (shorter code) | 4.14 |
| `v3` | `JMP32` class and full 32-bit ALU (`-mattr=+alu32`): smaller, faster code, easier verification | 5.1 |
| `v4` | sign-extending loads (`MEMSX`) and moves (`MOVSX`), signed `SDIV`/`SMOD`, unconditional byte swap `BSWAP`, 32-bit-offset `gotol` | 6.6 |

**Atomics** (`STX | ATOMIC`, 5.12): `BPF_ADD`, `BPF_AND`, `BPF_OR`, `BPF_XOR` (with optional `BPF_FETCH` returning the old value), `BPF_XCHG`, `BPF_CMPXCHG`. Clang emits them for `__sync_fetch_and_add()`, `__sync_lock_test_and_set()`, `__sync_val_compare_and_swap()`… (32-bit forms need `-mcpu=v3`).

```sh
clang -O2 -g --target=bpf -mcpu=v3 -c prog.bpf.c -o prog.bpf.o   # v3: safe on 5.1+
clang --target=bpf -mcpu=help 2>&1 | head                         # list supported CPUs
llvm-objdump -d --no-show-raw-insn prog.bpf.o                     # disassemble
bpftool prog dump xlated id 42 opcodes                            # what the kernel kept
```

::: tip
`-mcpu=probe` asks clang to detect the ISA version supported by the **build** machine: do not use it when the target kernel differs. Pick an explicit version for reproducible builds.
:::

## Verifier limits {.dense .tight}

| Limit | Value | Notes |
|---|---|---|
| Instructions **processed** (privileged) | **1,000,000** | since 5.2 (before: 4096 instructions, 131,072 processed) — the size of the explored state space, not of the program |
| Program size, unprivileged | 4096 instructions | `BPF_MAXINSNS` |
| Stack per frame | **512 bytes** | use a per-CPU array map as scratch space for big structs |
| Call frames (bpf2bpf) | 8 | `MAX_CALL_FRAMES` |
| Tail calls in a chain | **33** | `MAX_TAIL_CALL_CNT` (32 on older kernels) |
| Stack with tail calls + bpf2bpf calls | 256 bytes per frame | when both are mixed (x86-64 5.10, arm64 6.0) |
| Maps used by one program | 64 | `MAX_USED_MAPS` |
| Loops | bounded loops since **5.3** | the verifier must prove termination; it may walk every iteration |
| `bpf_loop()` | up to 8,388,608 iterations | 5.17: the callback is verified **once** |
| Open-coded iterators, `bpf_for()` | — | 6.4: verified with state convergence, not unrolled |
| `may_goto` / `can_loop` | runtime budget | 6.9: loop guarded by an instruction count budget, exits when exhausted |
| Log buffer | user-supplied | `log_level` 1 = verbose on error, 2 = full, 4 = stats; `veristat` summarizes |

## Verifier errors cheat sheet (1/2) {.xdense .tight .code}

| Message (example) | Meaning | Fix |
|---|---|---|
| `R1 invalid mem access 'map_value_or_null'` | dereference of a `bpf_map_lookup_elem()` result without a `NULL` check | `if (!val) return 0;` before using it |
| `invalid access to packet, off=14 size=20, R2(id=0,off=14,r=14)` | packet read beyond the range proven by a bounds check | `if ((void *)(ip + 1) > data_end) return XDP_PASS;` before reading `ip` |
| `invalid mem access 'scalar'` | dereference of a value the verifier sees as a plain number (e.g. a kernel pointer read as an integer) | read through `bpf_probe_read_kernel()` / `BPF_CORE_READ()`, or keep the BTF type |
| `R1 type=scalar expected=fp, pkt, pkt_meta, map_key, map_value, …` | wrong kind of pointer passed to a helper | pass a stack buffer / map value, not a number |
| `R2 min value is negative, either use unsigned or 'var &= const'` | a size or index may be negative | use unsigned types, clamp: `len &= 0xff;` or `if (len > MAX) return 0;` |
| `unbounded memory access, make sure to bounds check any such access` | variable offset with no upper bound | compare with a constant limit **on the same register** that is used for the access |
| `math between pkt pointer and register with unbounded min value is not allowed` | pointer arithmetic with an unchecked variable | bound the variable both ways first |
| `invalid indirect read from stack R2 off -16+0 size 16` | helper reads uninitialized stack bytes | zero the struct: `struct key k = {};` or `__builtin_memset()` |
| `R0 !read_ok` | program (or callback) exits without setting a return value | add a `return` value on every path |

## Verifier errors cheat sheet (2/2) {.xdense .tight .code}

| Message (example) | Meaning | Fix |
|---|---|---|
| `back-edge from insn X to Y` | loop on a kernel without bounded-loop support (< 5.3), or not provably bounded | constant bound, `#pragma unroll`, `bpf_loop()`, `bpf_for()` |
| `BPF program is too large. Processed 1000001 insn` | state-space explosion: too many paths × iterations | split into tail calls / bpf2bpf functions, reduce branches, use `bpf_loop()`, help pruning with simpler control flow |
| `combined stack size of N calls is M. Too large` | 512-byte stack exceeded across nested calls | move buffers to a per-CPU array map |
| `Unreleased reference id=3 alloc_insn=12` | acquired socket / task / ringbuf record not released on some path | call `bpf_sk_release()`, `bpf_task_release()`, `bpf_ringbuf_submit/discard()` on **every** path |
| `unknown func bpf_xxx#N` / `program of this type cannot use helper bpf_xxx#N` | helper not available for this program type (or kernel too old) | choose another hook or a kfunc; check `bpftool feature probe` |
| `cannot call GPL-restricted function from non-GPL compatible program` | GPL-only helper with a non-GPL license string | `char LICENSE[] SEC("license") = "Dual BSD/GPL";` |
| `invalid access to map value, value_size=8 off=8 size=8` | read/write past the end of a map value | fix the struct layout or the offset check |
| `unreachable insn N` / `jump out of range` | dead code or broken object | rebuild with `-O2`; check inline assembly |
| `failed to find kernel BTF type ID of 'FUNC'` (libbpf) | fentry/LSM target unknown: function inlined, renamed or no BTF | pick another function, check `bpftool btf dump file /sys/kernel/btf/vmlinux | grep` |
| `libbpf: prog 'x': BPF program load failed: Operation not permitted` (`-EPERM`) | missing capability, or memlock limit on kernels < 5.11 | `CAP_BPF` + `CAP_PERFMON`/`CAP_NET_ADMIN`; `setrlimit(RLIMIT_MEMLOCK)` (libbpf ≥ 1.0 raises it automatically when needed) |

::: tip
Read the verifier log **bottom-up**: the last lines show the failing instruction and the register state; `bpftool prog load … -d` or `LIBBPF_LOG_LEVEL=debug` prints the full log; `llvm-objdump -S` maps instructions back to C lines (compile with `-g`).
:::

## Kernel feature matrix (1/2): 3.15 → 5.4 {.xdense .tight}

| Kernel | Key BPF features |
|---|---|
| **3.15** | internal eBPF interpreter; cBPF translated to eBPF |
| **3.16 / 3.18** | x86-64 JIT / `bpf()` syscall, maps, arm64 JIT |
| **3.19** | socket filters, hash and array maps |
| **4.1** | **kprobes**, `cls_bpf` / `act_bpf` for tc |
| **4.2 – 4.4** | tail calls; perf event array; **bpffs pinning**, unprivileged socket filters, tc direct-action |
| **4.7** | **tracepoints**, direct packet access |
| **4.8** | **XDP** |
| **4.9 – 4.10** | perf event programs; **cgroup** skb / sock programs, LWT, LRU maps |
| **4.12 – 4.13** | `BPF_PROG_TEST_RUN`, maps in maps; program/map **IDs**, sock_ops |
| **4.14 – 4.15** | sockmap, devmap, `-mcpu=v2`; cpumap, **bpftool in tree**, cgroup device |
| **4.16 – 4.17** | **bpf2bpf calls**; raw tracepoints, `bind()`/`connect()` hooks, sk_msg |
| **4.18** | **BTF**, **AF_XDP**, LIRC, seg6local |
| **4.19 – 4.20** | reuseport, cgroup storage; flow dissector, queue/stack maps |
| **5.1 – 5.2** | `JMP32` (`-mcpu=v3`), spin locks; **1M instructions**, **global data**, cgroup sysctl, sk storage |
| **5.3 – 5.4** | **bounded loops**, cgroup sockopt; **vmlinux BTF** (`/sys/kernel/btf/vmlinux`), devmap hash |

## Kernel feature matrix (2/2): 5.5 → 6.x {.xdense .tight}

| Kernel | Key BPF features |
|---|---|
| **5.5 – 5.6** | **BPF trampoline** (fentry/fexit, tp_btf), mmap()able arrays; **struct_ops** (TCP CC in BPF), freplace, batch map ops |
| **5.7** | **BPF LSM**, **bpf_link** (`BPF_LINK_CREATE`) |
| **5.8** | **ring buffer**, **iterators**, **`CAP_BPF`**, run-time stats |
| **5.9 – 5.10** | sk_lookup, `BPF_LINK_DETACH`; **sleepable** programs, inode storage, tail calls mixed with bpf2bpf calls (x86-64) |
| **5.11 – 5.13** | **memcg accounting** (no more `RLIMIT_MEMLOCK`), task storage; **atomics**; **kfuncs** |
| **5.15 – 5.17** | `SYSCALL` programs, timers; bloom filter, `CONFIG_BPF_UNPRIV_DEFAULT_OFF`; **`bpf_loop()`** |
| **5.18 – 5.19** | **kprobe multi**; **dynptr** |
| **6.0 – 6.1** | arm64 trampoline; user ring buffer, LoongArch JIT |
| **6.2 – 6.3** | allocated objects (`bpf_obj_new`), linked lists, rb-trees, cgroup storage v2, RCU kfuncs |
| **6.4** | **netfilter** programs, **open-coded iterators** |
| **6.6** | **tcx**, **uprobe multi**, **`-mcpu=v4`** |
| **6.7** | **netkit**, exceptions (`bpf_throw`) |
| **6.9** | **BPF token**, **arena**, `may_goto` |
| **6.10 – 6.12** | kprobe session; **sched_ext** (6.12) |

::: credit
Main source: iovisor/bcc "BPF Features by Linux Kernel Version" — <https://github.com/iovisor/bcc/blob/master/docs/kernel-versions.md>, completed from kernel release notes (<https://kernelnewbies.org>)
:::

## Privileges and capabilities {.dense .tight}

| Capability | Grants (since 5.8) |
|---|---|
| `CAP_BPF` | create maps, load most programs, BTF, iterate; **alone** only "safe" programs (no pointer leaks, no tracing) |
| `CAP_PERFMON` + `CAP_BPF` | **tracing** programs (kprobe, tracepoint, perf_event, fentry…), `bpf_probe_read_kernel()`, kernel pointers visible to the program |
| `CAP_NET_ADMIN` + `CAP_BPF` | **networking** programs and attachment (XDP, tc, cgroup skb, sockmap…) |
| `CAP_SYS_ADMIN` | everything; still required for some operations: enumerating IDs (`*_GET_NEXT_ID`), `*_GET_FD_BY_ID`, `bpf_probe_write_user()` debugging, older kernels (< 5.8) |
| none (unprivileged) | only socket filters and a few types, **if** `kernel.unprivileged_bpf_disabled = 0` |

- **BPF tokens** (6.9): an admin mounts a bpffs with `delegate_cmds=`, `delegate_maps=`, `delegate_progs=`, `delegate_attachs=` options inside a **user namespace**; a container then creates a token (`BPF_TOKEN_CREATE`) to use exactly those rights — libbpf uses it automatically via `LIBBPF_BPF_TOKEN_PATH`
- Container runtimes (Docker/containerd default seccomp profile) **block** `bpf()` unless `CAP_BPF`/`CAP_SYS_ADMIN` is granted

::: warn
`CAP_BPF` + `CAP_PERFMON` lets a process **read kernel memory**: treat it as root-equivalent in a threat model.
:::

## Sysctls and lockdown {.xdense .tight}

| Setting | Values | Effect |
|---|---|---|
| `kernel.unprivileged_bpf_disabled` | `0` allowed, `1` disabled **until reboot**, `2` disabled (can be set back to 0) | unprivileged `bpf()`; default `2` with `CONFIG_BPF_UNPRIV_DEFAULT_OFF` (most distributions) |
| `net.core.bpf_jit_enable` | `0` interpreter, `1` JIT, `2` JIT + debug dump | forced to `1` with `CONFIG_BPF_JIT_ALWAYS_ON` (interpreter not built, Spectre mitigation) |
| `net.core.bpf_jit_harden` | `0` off, `1` unprivileged, `2` all | **constant blinding** against JIT spraying |
| `net.core.bpf_jit_kallsyms` | `0` / `1` | export JITed program symbols (`bpf_prog_<tag>_<name>`) to `/proc/kallsyms` for `perf` |
| `net.core.bpf_jit_limit` | bytes | global JIT memory limit for **unprivileged** programs |
| `kernel.perf_event_paranoid` | `-1` … `2` (Debian/Ubuntu also `3`, `4`) | unprivileged perf events (affects `perf_event_open()` used to attach probes) |
| `kernel.kptr_restrict` | `0` / `1` / `2` | kernel addresses in `/proc/kallsyms`, `bpftool` output |
| Kernel **lockdown** (`/sys/kernel/security/lockdown`) | `none`, `integrity`, `confidentiality` | `integrity` blocks `bpf_probe_write_user()`; `confidentiality` also blocks reading kernel memory (`bpf_probe_read_kernel()`): most tracing tools stop working. Enabled by Secure Boot on some distributions |

```sh
sysctl kernel.unprivileged_bpf_disabled net.core.bpf_jit_enable net.core.bpf_jit_harden
cat /sys/kernel/security/lockdown        # [none] integrity confidentiality
```

## Kconfig options {.xdense .tight}

| Option | Needed for |
|---|---|
| `CONFIG_BPF`, `CONFIG_BPF_SYSCALL` | eBPF at all |
| `CONFIG_BPF_JIT`, `CONFIG_BPF_JIT_ALWAYS_ON` | JIT compiler; no interpreter (recommended) |
| `CONFIG_DEBUG_INFO_BTF`, `CONFIG_DEBUG_INFO_BTF_MODULES` | `/sys/kernel/btf/vmlinux`: **CO-RE**, fentry, LSM, kfuncs (needs `pahole`) |
| `CONFIG_BPF_EVENTS`, `CONFIG_KPROBES`, `CONFIG_KPROBE_EVENTS`, `CONFIG_UPROBES`, `CONFIG_UPROBE_EVENTS` | kprobes, uprobes, tracepoints for BPF |
| `CONFIG_FTRACE`, `CONFIG_FUNCTION_TRACER`, `CONFIG_DYNAMIC_FTRACE_WITH_DIRECT_CALLS` | BPF trampoline (fentry/fexit), `FPROBE` for kprobe multi |
| `CONFIG_FUNCTION_ERROR_INJECTION`, `CONFIG_BPF_KPROBE_OVERRIDE` | `bpf_override_return()`, `fmod_ret` |
| `CONFIG_BPF_LSM` + boot parameter `lsm=…,bpf` | BPF LSM programs |
| `CONFIG_CGROUPS`, `CONFIG_CGROUP_BPF` | cgroup programs |
| `CONFIG_NET_CLS_BPF`, `CONFIG_NET_ACT_BPF`, `CONFIG_NET_SCH_INGRESS` | tc programs, `clsact` qdisc |
| `CONFIG_XDP_SOCKETS` | AF_XDP |
| `CONFIG_BPF_STREAM_PARSER` | sockmap `sk_skb` |
| `CONFIG_LWTUNNEL_BPF`, `CONFIG_IPV6_SEG6_BPF` | LWT and SRv6 programs |
| `CONFIG_NETFILTER_BPF_LINK` | netfilter programs (6.4+) |
| `CONFIG_SCHED_CLASS_EXT` | sched_ext schedulers (6.12+) |
| `CONFIG_BPF_UNPRIV_DEFAULT_OFF` | `unprivileged_bpf_disabled = 2` at boot |
| `CONFIG_IKHEADERS`, `CONFIG_IKCONFIG_PROC` | kernel headers / config inside the kernel (BCC without headers, `__kconfig`) |

```sh
zgrep -E 'CONFIG_(BPF|DEBUG_INFO_BTF)' /proc/config.gz 2>/dev/null || grep -E 'CONFIG_(BPF|DEBUG_INFO_BTF)' /boot/config-$(uname -r)
```

## Object lifetime: FDs, pins and links {.dense}

::: columns
::: {.column width="58%"}
![](diagrams/f-object-lifetime.svg)
:::
::: column
- A program or map is freed when its **last reference** goes away: FD, bpffs pin, link, attachment, or a map holding it (prog array)
- Legacy attachments (netlink XDP, `tc filter`, `BPF_PROG_ATTACH`) hold the program **themselves**: it stays after the loader exits, until someone detaches it
- A **bpf_link** owns the attachment: closing the **last link FD detaches** the program — unless the link is **pinned**
:::
:::

## bpffs, pinning and links in practice {.code}

```sh
mount | grep -q /sys/fs/bpf || sudo mount -t bpf bpf /sys/fs/bpf     # usually done by systemd

sudo bpftool prog load xdp.bpf.o /sys/fs/bpf/xdp_fw                   # load + pin the program
sudo bpftool net attach xdp pinned /sys/fs/bpf/xdp_fw dev eth0        # attach (netlink)
sudo bpftool link list                                                # active links
sudo bpftool link pin id 17 /sys/fs/bpf/xdp_fw_link                   # keep a link alive
sudo bpftool map pin id 23 /sys/fs/bpf/flows                          # share a map by path

sudo rm /sys/fs/bpf/xdp_fw_link        # unpin: last reference gone -> detached
sudo bpftool link detach id 17         # force detach, even if FDs are still open (5.9+)
```

## Attachment styles compared {.dense}

| Approach | Survives loader exit | Replace atomically | Who can detach |
|---|---|---|---|
| Legacy attach (netlink, `tc`, `PROG_ATTACH`) | yes | `XDP_FLAGS_REPLACE` / `BPF_F_REPLACE` | anybody with the capability |
| `bpf_link` held by an FD | **no** (auto-cleanup on crash) | `BPF_LINK_UPDATE` | owner of the FD, or `link detach` |
| Pinned `bpf_link` | yes | `BPF_LINK_UPDATE` | remove the pin, or `link detach` |

::: tip
Daemons (Cilium, Katran, bpfman) pin links and maps under their own directory, e.g. `/sys/fs/bpf/<app>/`, so an upgrade can reload programs **without** losing state or traffic.
:::

## Probing kernel features with bpftool {.xcode .xdense}

```text
$ bpftool feature help
Usage: bpftool feature probe [COMPONENT] [full] [unprivileged] [macros [prefix PREFIX]]
       bpftool feature list_builtins GROUP
       COMPONENT := { kernel | dev NAME }
       GROUP := { prog_types | map_types | attach_types | link_types | helpers }

$ bpftool feature probe unprivileged          # as a normal user (Ubuntu 24.04, kernel 6.8)
Scanning system configuration...
bpf() syscall restricted to privileged users (admin can change)
JIT compiler is enabled
CONFIG_BPF_JIT_ALWAYS_ON is set to y
CONFIG_DEBUG_INFO_BTF is set to y
CONFIG_BPF_LIRC_MODE2 is not set
...
$ bpftool feature list_builtins link_types    # what this bpftool knows
unspec raw_tracepoint tracing cgroup iter netns xdp perf_event kprobe_multi
struct_ops netfilter tcx uprobe_multi netkit
```

- `sudo bpftool feature probe kernel` adds: supported **program types**, **map types**, **helpers per program type**, large-insn-limit, bounded loops, ISA v2/v3/v4 extensions
- `sudo bpftool feature probe dev eth0`: what a **NIC** can offload
- `bpftool -j feature probe` (JSON) or `macros prefix FEAT_` (C header) for build systems
- From C: `libbpf_probe_bpf_prog_type()`, `libbpf_probe_bpf_map_type()`, `libbpf_probe_bpf_helper()`

## Paths and files reference {.xdense .tight}

| Path | Content |
|---|---|
| `/sys/fs/bpf/` | **bpffs**: pinned programs, maps, links |
| `/sys/kernel/btf/vmlinux`, `/sys/kernel/btf/<module>` | kernel / module **BTF** (`bpftool btf dump file … format c > vmlinux.h`) |
| `/sys/kernel/tracing/` (old: `/sys/kernel/debug/tracing/`) | **tracefs** |
| `…/tracing/trace_pipe` | `bpf_printk()` output (consuming read) |
| `…/tracing/events/<cat>/<name>/format` | tracepoint record layout (`tp/` programs) |
| `…/tracing/available_events`, `available_filter_functions` | tracepoints; functions that ftrace (and fentry/kprobe on ftrace) can hook |
| `…/tracing/kprobe_events`, `uprobe_events`, `kprobe_profile` | tracefs probes (hits, misses) |
| `/sys/kernel/debug/kprobes/list`, `…/kprobes/blacklist` | active kprobes, functions that cannot be probed |
| `/proc/kallsyms` | kernel symbols, incl. JITed BPF programs (`[bpf]`) |
| `/proc/sys/kernel/unprivileged_bpf_disabled`, `/proc/sys/net/core/bpf_jit_*` | sysctls |
| `/proc/<pid>/fdinfo/<fd>` | `prog_type`, `prog_id`, `map_type`, `max_entries`, `memlock` of a BPF FD |
| `/proc/config.gz`, `/boot/config-$(uname -r)` | kernel configuration |
| `/sys/kernel/security/lockdown` | lockdown mode |
| `/sys/fs/bpf/progs.debug`, `/sys/fs/bpf/maps.debug` | `CONFIG_BPF_PRELOAD`: text list of all programs / maps |
| `/proc/self/mountinfo` | where bpffs / tracefs / debugfs are mounted |

::: tip
`ls -l /proc/<pid>/fd | grep bpf` then `cat /proc/<pid>/fdinfo/<fd>` tells which BPF objects a process holds — or simply `bpftool prog show` / `bpftool map show` (column `pids`).
:::

# XIX. The Networking Ecosystem

## Networking with eBPF: the big picture {.xdense}

- Section VII followed **one packet through Cilium**; section XIII showed how to load XDP and tc programs with `ip` and `tc`. This section maps **every networking hook**, then the **tools and projects** built on them
- Three families of hooks:
  - **Packet hooks** see raw frames or `sk_buff`s: XDP, tc/tcx, netkit, netfilter, lwt, flow_dissector, cgroup_skb
  - **Socket hooks** act on sockets, not packets: cgroup `sock`/`sock_addr`, sockops, sockmap (`sk_msg`, `sk_skb`), `sk_lookup`, `sk_reuseport`
  - **Behavior hooks** replace kernel logic: `struct_ops` TCP congestion control, TCP header options
- Four kinds of users:
  - **Fast path**: DDoS filters, L4 load balancers (Katran, Unimog, LoxiLB), AF_XDP user-space networking
  - **Kubernetes networking**: Cilium, Calico eBPF data plane, Merbridge
  - **Observability**: Hubble, pwru, Retis, ipftrace2, xdpdump, bpftrace
  - **Kernel tuning**: congestion control written in BPF, custom TCP options

::: tip
Rule of thumb: act as **early** as possible (XDP) for drop and forward decisions, at the **socket** for service load balancing, and at **tc** when you need the `sk_buff` (metadata, cgroups, egress).
:::

## Map of the networking hooks {.image}

![](diagrams/g-net-hooks.svg)

## Packet program types {.dense .tight}

| Hook (`SEC()` name) | Context | Since | Typical use |
|---|---|---|---|
| **XDP** (`xdp`, `xdp.frags`) | `xdp_md` (raw frame) | 4.8 | DDoS drop, L4 LB, forwarding, AF_XDP |
| **tc** `cls_bpf` (`tc`, `classifier`) | `__sk_buff` | 4.1 (direct-action 4.4) | Ingress/egress policy, NAT, encapsulation |
| **tcx** (`tcx/ingress`, `tcx/egress`) | `__sk_buff` | 6.6 | Same as tc, link-based, ordered multi-program, no qdisc |
| **netkit** (`netkit/primary`, `netkit/peer`) | `__sk_buff` | 6.7 | veth replacement for containers, program inside the device |
| **cgroup_skb** (`cgroup_skb/ingress`, `/egress`) | `__sk_buff` | 4.10 | Per-cgroup accounting and filtering |
| **flow_dissector** | `__sk_buff` | 4.20 | Custom parsing for hashing (RSS, ECMP) |
| **netfilter** (`netfilter`) | `bpf_nf_ctx` | 6.4 | BPF program at a netfilter hook, alongside nftables |
| **lwt** (`lwt_in`, `lwt_out`, `lwt_xmit`, `lwt_seg6local`) | `__sk_buff` | 4.10 (seg6local 4.18) | Per-route encapsulation, SRv6 |

## Socket and behavior program types {.dense .tight}

| Hook (`SEC()` name) | Context | Since | Typical use |
|---|---|---|---|
| **cgroup sock** (`cgroup/sock_create`, …) | `bpf_sock` | 4.10 | Allow/deny socket creation, set options |
| **cgroup sock_addr** (`cgroup/connect4`, `bind6`, `sendmsg4`, …) | `bpf_sock_addr` | 4.17 | Rewrite destination at `connect()`: socket-level LB |
| **sockops** (`sockops`) | `bpf_sock_ops` | 4.13 | TCP events: tune per connection, fill a sockmap |
| **sk_msg** / **sk_skb** (sockmap) | `sk_msg_md` / `__sk_buff` | 4.17 / 4.14 | Socket-to-socket redirect, L7 parsing |
| **sk_lookup** (`sk_lookup`) | `bpf_sk_lookup` | 5.9 | Pick the listening socket for a packet |
| **sk_reuseport** | `sk_reuseport_md` | 4.19 | Choose a socket inside a `SO_REUSEPORT` group |
| **socket filter** (`socket`) | `__sk_buff` | 3.19 | Filter what one socket receives (eBPF successor of `SO_ATTACH_FILTER`) |
| **struct_ops** `tcp_congestion_ops` | per-callback | 5.6 | Congestion control algorithm in BPF |

## XDP: actions and attachment modes {.xdense}

::: columns
::: column
### Return codes

| Action | Effect |
|---|---|
| `XDP_ABORTED` | Drop and fire the `xdp:xdp_exception` tracepoint (program error) |
| `XDP_DROP` | Drop silently: the cheapest action |
| `XDP_PASS` | Continue to the normal stack (skb allocation) |
| `XDP_TX` | Bounce the frame out of the **same** interface |
| `XDP_REDIRECT` | Send to another NIC, CPU or AF_XDP socket via `bpf_redirect()` / `bpf_redirect_map()` |

Redirect maps: `DEVMAP` (4.14), `CPUMAP` (4.15), `XSKMAP` (4.18), `DEVMAP_HASH` (5.4).
:::
::: column
### Modes (`XDP_FLAGS_*`)

| Mode | Flag | `ip link` keyword | Notes |
|---|---|---|---|
| **Native** | `DRV_MODE` | `xdpdrv` | In the driver, before skb allocation. Needs driver support |
| **Generic** | `SKB_MODE` | `xdpgeneric` | After skb allocation, any device. Slow: for testing and fallback |
| **Offload** | `HW_MODE` | `xdpoffload` | Runs on the NIC (Netronome/Corigine NFP SmartNICs) |

- `ip link set … xdp` tries native, then falls back to generic
- One program per interface and mode, unless you use the **libxdp dispatcher** or a **bpf_link** (5.9+, `bpf_xdp_attach()` / `bpf_program__attach_xdp()`)
:::
:::

## XDP building blocks {.dense}

- **Packet access**: `ctx->data` … `ctx->data_end`, every access **bounds-checked** for the verifier
- **Resizing**: `bpf_xdp_adjust_head()` (push/pop headers, encapsulation), `bpf_xdp_adjust_tail()` (trim/grow), `bpf_xdp_adjust_meta()` (metadata area in front of the packet, readable later by tc as `__sk_buff->data_meta`)
- **Lookups**: `bpf_fib_lookup()` (kernel routing table and neighbors: XDP routers), `bpf_skc_lookup_tcp()` / `bpf_tcp_gen_syncookie()` (SYN-flood defense in XDP)
- **Multi-buffer ("frags")**, kernel **5.18**: frames larger than one page (jumbo MTU, GRO/LRO, TSO). The program declares it with `SEC("xdp.frags")` (sets `BPF_F_XDP_HAS_FRAGS`) and reads data with `bpf_xdp_load_bytes()` / `bpf_xdp_store_bytes()`, length with `bpf_xdp_get_buff_len()`
- **RX metadata kfuncs**, kernel **6.3**: `bpf_xdp_metadata_rx_hash()`, `bpf_xdp_metadata_rx_timestamp()` (then VLAN tag in later kernels), when the driver implements them
- **Features**: since 6.3 drivers advertise their XDP capabilities (`NETDEV_XDP_ACT_BASIC`, `_REDIRECT`, `_NDO_XMIT`, `_XSK_ZEROCOPY`, `_RX_SG`, …) through the `netdev` netlink family

::: warn
Native XDP programs that are **not** frags-aware are refused on interfaces whose MTU does not fit a single buffer: keep the MTU at the driver's limit or write an `xdp.frags` program.
:::

## AF_XDP: kernel bypass without leaving the kernel {.image}

![](diagrams/g-afxdp.svg)

## AF_XDP: how it works {.dense}

- **AF_XDP** (`PF_XDP` sockets, kernel **4.18**): an XDP program redirects frames to a socket in user space through an **`XSKMAP`**, keyed by **RX queue index**
- **UMEM**: a user-space memory area split into equal **frames** (typically 2 KiB or 4 KiB), registered with the kernel and shared by **four single-producer/single-consumer rings**:
  - **FILL** (user → kernel): free frames the driver may receive into
  - **RX** (kernel → user): received packets (descriptor = UMEM offset + length)
  - **TX** (user → kernel): packets to send
  - **COMPLETION** (kernel → user): TX frames that the kernel is done with
- **Copy vs. zero-copy**: with `XDP_ZEROCOPY` the NIC DMAs straight into UMEM (driver support needed: ice, i40e, ixgbe, mlx5, …); `XDP_COPY` works everywhere
- **`XDP_USE_NEED_WAKEUP`** (5.4): the application only calls `sendto()`/`poll()` when the kernel asks for it, which saves syscalls under load
- The NIC queue must receive the right traffic: steer it with **ethtool ntuple rules** or RSS, and bind one socket per queue

::: tip
Unlike DPDK, the NIC stays a normal Linux interface: traffic that the XDP program does not redirect (`XDP_PASS`) still reaches the kernel stack, SSH included.
:::

## AF_XDP: code skeleton {.xcode}

::: columns
::: column
Kernel side: redirect each queue to its socket

```c
// SPDX-License-Identifier: GPL-2.0
#include <linux/bpf.h>
#include <bpf/bpf_helpers.h>

struct {
    __uint(type, BPF_MAP_TYPE_XSKMAP);
    __uint(max_entries, 64);          /* >= number of RX queues */
    __type(key, __u32);
    __type(value, __u32);
} xsks_map SEC(".maps");

SEC("xdp")
int xsk_redirect(struct xdp_md *ctx)
{
    /* low bits of flags = action when the key is
     * missing (kernel 5.3+): fall back to the stack */
    return bpf_redirect_map(&xsks_map, ctx->rx_queue_index,
                            XDP_PASS);
}

char LICENSE[] SEC("license") = "GPL";
```
:::
::: column
User side with libxdp (`<xdp/xsk.h>`)

```c
struct xsk_ring_prod fill, tx;
struct xsk_ring_cons comp, rx;
struct xsk_umem *umem;
struct xsk_socket *xsk;

/* 1. register the buffer area */
xsk_umem__create(&umem, bufs, NUM_FRAMES * FRAME_SIZE,
                 &fill, &comp, NULL);
/* 2. one socket per (interface, queue) */
xsk_socket__create(&xsk, "eth0", 0 /* queue */, umem,
                   &rx, &tx, &cfg);  /* cfg.bind_flags =
                       XDP_ZEROCOPY | XDP_USE_NEED_WAKEUP */
/* 3. give frames to the kernel: FILL ring */
xsk_ring_prod__reserve(&fill, n, &idx);
/*    ... *xsk_ring_prod__fill_addr(&fill, idx++) = addr; */
xsk_ring_prod__submit(&fill, n);
/* 4. receive */
n = xsk_ring_cons__peek(&rx, BATCH, &idx);
for (i = 0; i < n; i++) {
    const struct xdp_desc *d = xsk_ring_cons__rx_desc(&rx, idx + i);
    void *pkt = xsk_umem__get_data(bufs, d->addr);
    /* process d->len bytes, then recycle the frame */
}
xsk_ring_cons__release(&rx, n);
```
:::
:::

::: credit
API from libxdp `xsk.h` (moved out of libbpf in libbpf 1.0). Full example: xdp-tutorial `advanced03-AF_XDP`, xdp-tools `xdp-bench`/`xsk` samples
:::

## AF_XDP in real software {.dense .tight}

| Project | How it uses AF_XDP | Enable it |
|---|---|---|
| **DPDK** | `af_xdp` poll-mode driver: DPDK applications on a normal kernel interface, no NIC unbinding | `--vdev net_af_xdp0,iface=eth0,start_queue=0,queue_count=1` |
| **Open vSwitch** | `afxdp` netdev type for the userspace (DPDK-less) datapath | `ovs-vsctl add-port br0 eth0 -- set interface eth0 type="afxdp"` |
| **Suricata** (≥ 7.0) | AF_XDP capture mode for IDS/IPS | `af-xdp:` section in `suricata.yaml` |
| **Cloudflare, game servers, packet generators** | Custom L4 processing at line rate | libxdp `xsk` API |
| **xdp-tools** | `xdp-bench` and samples exercise AF_XDP | see next slides |

- **Pros**: kernel keeps control of the NIC (`ip`, `ethtool`, monitoring still work), only selected traffic is diverted, standard security model (`CAP_NET_RAW` + `CAP_BPF`/`CAP_NET_ADMIN` to load)
- **Cons**: one socket per queue to manage, zero-copy depends on the driver, per-packet cost still higher than full DPDK on some NICs

## libxdp and xdp-tools {.dense}

::: columns
::: column
### libxdp

- Library from the **XDP project** on top of libbpf: <https://github.com/xdp-project/xdp-tools>
- License: **LGPL-2.1 or BSD-2-Clause** (library), **GPL-2.0** (tools)
- Provides:
  - **multi-program XDP** through a dispatcher
  - the **AF_XDP `xsk` API** (`<xdp/xsk.h>`)
  - pinning and status helpers for XDP programs
- Packages: `libxdp-dev`, `xdp-tools` (Debian/Ubuntu), `libxdp-devel`, `xdp-tools` (Fedora/RHEL)
:::
::: column
### The tools

| Tool | Purpose |
|---|---|
| `xdp-loader` | Load/unload/list XDP programs, dispatcher-aware |
| `xdpdump` | tcpdump-like capture **at the XDP hook**, before and after a program |
| `xdp-filter` | Ready-made packet filter (IP, port, MAC), allow/deny |
| `xdp-bench` | XDP performance benchmarks (drop, pass, tx, redirect) |
| `xdp-monitor` | XDP statistics from tracepoints (redirect errors, exceptions) |
| `xdp-trafficgen` | XDP-based packet generator (for lab testbeds) |
:::
:::

## libxdp: several XDP programs on one interface {.image}

![](diagrams/g-libxdp-dispatcher.svg)

## libxdp dispatcher: how it works {.xdense}

- The kernel allows **one** XDP program per interface (per mode). libxdp attaches a **dispatcher** and plugs each user program into it as an **`freplace`** extension (`BPF_PROG_TYPE_EXT`); full multi-attach needs kernel **5.10+**
- Each program declares its **priority** and its **chain-call actions** in BTF metadata:

```c
#include <xdp/xdp_helpers.h>

struct {
    __uint(priority, 10);
    __uint(XDP_PASS, 1);        /* continue to the next program on XDP_PASS */
} XDP_RUN_CONFIG(my_filter);

SEC("xdp")
int my_filter(struct xdp_md *ctx) { /* ... */ return XDP_PASS; }
```

- Programs run in ascending priority; the first action **not** in the program's chain-call set is the final verdict
- State lives in `bpffs` (`/sys/fs/bpf/xdp/…`) so several **independent tools** (a firewall, a load balancer, a monitor) can coexist and be added or removed without reloading the others

::: tip
Use libxdp (or `xdp-loader`) as soon as more than one component wants XDP on the same NIC: a plain `ip link set … xdp` would replace the other program.
:::

## xdp-loader and xdp-filter in practice {.code}

::: columns
::: column
```sh
# Load a program (native mode by default)
sudo xdp-loader load eth0 prog.o
# Force generic (skb) mode, choose the section
sudo xdp-loader load -m skb -s xdp eth0 prog.o

# Programs on each interface, with dispatcher details
sudo xdp-loader status

# Remove one program (by id) or all of them
sudo xdp-loader unload eth0 --id 42
sudo xdp-loader unload eth0 --all
```
:::
::: column
```sh
# Stateless filter: load, then add rules
sudo xdp-filter load eth0
sudo xdp-filter port 23              # drop telnet
sudo xdp-filter ip 192.0.2.10        # drop this address
sudo xdp-filter status               # rules + counters
sudo xdp-filter unload eth0

# Allow-list policy instead of deny-list
sudo xdp-filter load -p deny eth0
```
:::
:::

- `-m` takes `native`, `skb` or `hw`; `-p` sets the default policy of `xdp-filter` (`allow` by default)
- Options and features vary with the xdp-tools version: check `xdp-loader help` / `man xdp-filter`

## xdpdump, xdp-bench, xdp-monitor {.dense}

::: columns
::: column
### xdpdump

- Captures packets **at the XDP hook** with `fentry`/`fexit` programs attached to the running XDP program: you see packets **before** the program runs and **with its verdict** after
- Writes **pcap/pcapng**, readable by Wireshark; no built-in BPF filter or decoder
- Falls back to libpcap when no XDP program is loaded

```sh
sudo xdpdump -i eth0 -w xdp.pcap
sudo xdpdump -i eth0 --rx-capture entry,exit
```
:::
::: column
### xdp-bench and xdp-monitor

- `xdp-bench drop eth0`: baseline (best case) per-core XDP performance of the interface
- `xdp-bench redirect eth0 eth1`, `xdp-bench tx eth0`: forwarding benchmarks
- `xdp-monitor`: live counters from the `xdp:*` tracepoints (exceptions, redirect errors, cpumap/devmap)
- `xdp-trafficgen udp eth0 …`: generate test traffic **on an isolated lab link only**

::: warn
Benchmarks and traffic generators load programs and send packets: run them only on dedicated test interfaces.
:::
:::
:::

## xdp-tutorial: the reference course {.xdense}

- <https://github.com/xdp-project/xdp-tutorial> — maintained by the XDP project (Red Hat and kernel developers), GPL-2.0, uses libbpf + libxdp
- Lessons, in order:

| Track | Lessons | You learn |
|---|---|---|
| **basic** | `basic01-xdp-pass` … `basic04-pinning-maps` | Load/unload, maps, user-space stats, pinning |
| **packet** | `packet01-parsing`, `packet02-rewriting`, `packet03-redirecting` | Safe header parsing, rewriting, `XDP_TX`/`XDP_REDIRECT`, `bpf_fib_lookup` router |
| **tracing** | `tracing01-xdp-simple` … `tracing04-xdp-tcpdump` | XDP tracepoints, perf events, a mini tcpdump |
| **advanced** | `advanced03-AF_XDP` and others | AF_XDP sockets, traffic shaping ideas |

- Each lesson has an `assignments` list and a solution directory; a `testenv` script creates **veth namespaces** so nothing touches a real NIC

```sh
git clone --recurse-submodules https://github.com/xdp-project/xdp-tutorial
cd xdp-tutorial && ./configure && make
sudo ./testenv/testenv.sh setup --name veth-basic02   # isolated test env
```

## tc, tcx and netkit: what changed {.dense .tight}

| | **tc `cls_bpf`** (4.1) | **tcx** (6.6) | **netkit** (6.7) |
|---|---|---|---|
| Attachment | Filter in a `clsact` qdisc, identified by `pref`/`handle` | **bpf_link** on the device (`BPF_TCX_INGRESS`/`EGRESS`) | Program owned by a **virtual device pair** (`BPF_NETKIT_PRIMARY`/`PEER`) |
| Ownership | Anyone with `CAP_NET_ADMIN` can replace it | Link held by an fd or a pin: no accidental removal | Same, link-based |
| Ordering | By priority number | `BPF_F_BEFORE`/`BPF_F_AFTER` relative to another program, `expected_revision` check (`bpf_mprog`) | Same as tcx |
| Return codes | `TC_ACT_OK`, `TC_ACT_SHOT`, `TC_ACT_REDIRECT`, … | `TCX_NEXT` (−1), `TCX_PASS` (0), `TCX_DROP` (2), `TCX_REDIRECT` (7) | `NETKIT_NEXT`, `NETKIT_PASS`, `NETKIT_DROP`, `NETKIT_REDIRECT` (same values) |
| Tools | `tc filter add … bpf da obj` | libbpf `bpf_program__attach_tcx()`, `bpftool net show` | `ip link add … type netkit`, `bpf_program__attach_netkit()` |
| Use | Everything, legacy-compatible | New tc-style programs, Cilium on 6.6+ | Pod networking without veth overhead (Cilium) |

- **netkit** runs the pod's egress program **inside the device's xmit routine**, then switches network namespace without the veth backlog queue: Cilium reports throughput close to the host's for pods
- Both tcx and classic tc can coexist on a device; tcx programs run **before** the `clsact` filters

## Cilium: overview {.dense}

::: columns
::: column
- **Cilium**: eBPF-based **CNI** for Kubernetes — networking, security and observability
- Upstream: <https://github.com/cilium/cilium>, docs <https://docs.cilium.io>
- License: **Apache-2.0** (user space), **GPL-2.0 / BSD-2-Clause** (BPF datapath)
- Status: **CNCF graduated** (October 2023); default or optional data plane of several managed Kubernetes offerings (e.g. GKE Dataplane V2, AKS Azure CNI powered by Cilium)
- Requirements: a recent kernel — see the "System Requirements" page of your Cilium release; many features (netkit, tcx, BIG TCP IPv4) need 6.x kernels
:::
::: column
### Main features

- **Identity-based policy** L3–L7 (`CiliumNetworkPolicy`), DNS-aware policies
- **kube-proxy replacement**: Services in eBPF (socket-LB, NodePort, Maglev, DSR)
- **Routing**: native routing or VXLAN/Geneve tunnels, BGP control plane, egress gateway
- **Encryption**: WireGuard or IPsec, node-to-node and pod-to-pod
- **Cluster Mesh**: multi-cluster Services and policy
- **Service mesh** without sidecars, Gateway API, mutual authentication
- **Hubble** observability
:::
:::

## Cilium architecture {.image}

![](diagrams/g-cilium-arch.svg)

## Cilium: kube-proxy replacement {.dense}

- **Socket-level load balancing** (`cgroup/connect4`, `connect6`, `sendmsg4/6`, `recvmsg4/6`, `getpeername`): the Service VIP is translated to a backend **once, at `connect()`**; packets then carry the backend address — no per-packet DNAT, no conntrack entry for east-west traffic
- **NodePort / LoadBalancer / ExternalIPs** in tc (or **XDP** with `loadBalancer.acceleration=native` on supported NICs)
- **Backend selection**: random or **Maglev** consistent hashing (`loadBalancer.algorithm=maglev`) so that backend changes disturb few connections
- **DSR** (`loadBalancer.mode=dsr`): replies go straight from the backend to the client, skipping the LB node; `hybrid` mode = DSR for TCP, SNAT for UDP
- **Session affinity**, `externalTrafficPolicy=Local`, health-check NodePort, topology-aware hints

```sh
helm install cilium cilium/cilium -n kube-system \
  --set kubeProxyReplacement=true \
  --set k8sServiceHost=<API_SERVER_IP> --set k8sServicePort=6443
kubectl -n kube-system exec ds/cilium -- cilium-dbg status --verbose | grep -A20 KubeProxyReplacement
```

::: tip
The setting is `kubeProxyReplacement=true` in recent releases (older releases used `strict`/`partial`): check the docs of your version.
:::

## Cilium: datapath performance features {.xdense .tight}

| Feature | Mechanism | Kernel |
|---|---|---|
| **BPF host routing** | Pod traffic bypasses the host's iptables and upper stack: `bpf_redirect_peer()` (ingress into the pod netns) and `bpf_redirect_neigh()` (egress with neighbor resolution) | 5.10 |
| **Bandwidth Manager** | Per-pod egress rate limit with **EDT** (Earliest Departure Time): a tc program stamps `skb->tstamp`, the **fq** qdisc releases packets at that time — no HTB queues; optional **BBR** for pods | 5.1 (EDT), 5.18 (BBR for pods) |
| **BIG TCP** | GSO/GRO aggregates up to 512 KiB instead of 64 KiB: fewer packets through the stack | 5.19 (IPv6), 6.3 (IPv4) |
| **netkit** devices | Replace veth pairs, program runs inside the device | 6.7 |
| **XDP acceleration** | NodePort and prefilter (CIDR deny lists) at the driver level | native XDP driver |

```sh
helm upgrade cilium cilium/cilium -n kube-system --reuse-values \
  --set bandwidthManager.enabled=true --set bpf.masquerade=true \
  --set enableIPv6BIGTCP=true
```

## Cilium: day-2 commands {.code}

::: columns
::: column
```sh
# cilium CLI (outside the cluster)
cilium install            # or: helm install
cilium status --wait
cilium connectivity test  # end-to-end checks
cilium config view
cilium hubble enable --ui
cilium clustermesh status
cilium sysdump            # support bundle
```
:::
::: column
```sh
# cilium-dbg, inside an agent pod
alias cdbg='kubectl -n kube-system exec ds/cilium -- cilium-dbg'
cdbg status --verbose
cdbg endpoint list
cdbg service list
cdbg bpf lb list               # Service -> backends map
cdbg bpf ct list global        # conntrack table
cdbg bpf nat list
cdbg bpf ipcache list          # IP -> security identity
cdbg bpf policy get --all
cdbg monitor --type drop       # live drop events
```
:::
:::

- `cilium-dbg` was called `cilium` inside the agent before Cilium 1.15; old blog posts use `cilium bpf …`
- The maps are also visible with `bpftool map show` on the node (`cilium_lb4_services_v2`, `cilium_ct4_global`, `cilium_ipcache`, …)

## Hubble: network observability for Cilium {.dense}

::: columns
::: column
- **Hubble** reads the flow events emitted by Cilium's BPF programs (forward, drop with reason, policy verdict, L7 for DNS/HTTP/Kafka when enabled)
- Components:
  - **Hubble server** inside each cilium-agent
  - **Hubble Relay**: cluster-wide gRPC API
  - **hubble CLI** and **Hubble UI** (service map)
  - **Prometheus metrics** (`hubble.metrics.enabled`)
- Upstream: <https://github.com/cilium/hubble> (Apache-2.0)
:::
::: column
```sh
cilium hubble enable --ui
cilium hubble port-forward &
hubble status
hubble observe -f                       # follow all flows
hubble observe --verdict DROPPED -f
hubble observe --pod default/frontend --protocol tcp
hubble observe --namespace kube-system --type l7
hubble observe --to-port 53 --protocol udp
hubble observe -o json | jq .flow.drop_reason_desc
cilium hubble ui                        # open the UI
```
:::
:::

::: tip
`--verdict DROPPED` plus the **drop reason** (`POLICY_DENIED`, `CT_MAP_INSERTION_FAILED`, …) answers most "why does my pod not connect" tickets in minutes.
:::

## Calico eBPF data plane {.dense}

- **Calico** (Tigera): Kubernetes networking and policy, <https://github.com/projectcalico/calico>, **Apache-2.0**; data planes: **iptables**, **nftables**, **eBPF**, Windows HNS, VPP
- The **eBPF data plane**:
  - tc programs on workload and host interfaces implement **policy, NAT and Service load balancing**, replacing kube-proxy
  - **connect-time load balancing** (cgroup `connect` hooks) for pod-to-Service traffic
  - preserves the **client source IP** for NodePort traffic, supports **DSR**
  - XDP is used to accelerate **host endpoint** deny rules (`doNotTrack` policies, DoS mitigation)
- Requirements: a supported distribution with a recent enough kernel (see "eBPF data plane requirements"); BPF filesystem mounted; kube-proxy disabled or ignored

```sh
# with the Tigera operator
kubectl patch installation.operator.tigera.io default --type merge \
  -p '{"spec":{"calicoNetwork":{"linuxDataplane":"BPF"}}}'
calicoctl get felixconfiguration default -o yaml | grep -i bpf
```

- Cilium vs. Calico eBPF: both replace kube-proxy with eBPF; Calico keeps the **same policy model** across iptables, nftables, eBPF and Windows, Cilium goes further into L7, service mesh and Hubble

## Katran: Meta's XDP layer 4 load balancer {.xdense}

::: columns
::: column
- **Katran**: library + BPF program for a high-performance **L4 load balancer** forwarding plane, used at Meta's edge; open-sourced in **May 2018**
- Upstream: <https://github.com/facebookincubator/katran>, **GPL-2.0**
- Design:
  - runs in **XDP** (native mode), one program per NIC, scales with RX queues
  - consistent hashing (**Maglev**-style) over the real servers, with a small LRU **connection table** per CPU
  - **IPIP / GUE encapsulation** toward the backends
  - **DSR**: backends reply directly to clients
  - VIPs announced with **BGP/ECMP**, so LB nodes scale out
:::
::: column
- The control plane is **not** included: you drive Katran through its C++ library or the gRPC example server (`katran_server_grpc`)
- Requirements: kernel with XDP + BPF helpers used by the program, backends configured to decapsulate IPIP (`ipip` tunnel interface, `rp_filter` relaxed)
- Good to read even if you never deploy it: one of the clearest production XDP programs (`katran/lib/bpf/balancer.bpf.c`)

::: credit
Source: Meta engineering blog, "Open-sourcing Katran, a scalable network load balancer" (2018), and the project README
:::
:::
:::

## Cloudflare: eBPF in production networking {.dense}

| System | What it is | eBPF part |
|---|---|---|
| **L4Drop** (2018) | Automatic L4 DDoS mitigation | XDP programs generated from attack fingerprints drop packets in the driver |
| **Unimog** (2020) | Edge L4 load balancer spreading connections across servers of a data center | XDP forwarding plane, encapsulates to the chosen server; daemon steers connections during server changes |
| **flowtrackd** (2021) | Stateful TCP flow tracking for Magic Transit DDoS protection | Tracks TCP state to drop out-of-state packets; see Cloudflare's blog for implementation details |
| **sk_lookup** (kernel 5.9) | Contributed by Cloudflare engineers | Lets one socket serve many IPs/ports without binding each: used for their edge proxies |
| **ebpf_exporter** | Prometheus exporter for custom eBPF metrics | <https://github.com/cloudflare/ebpf_exporter> (MIT) |

- Lessons shared in their blog: generate filters automatically, keep XDP programs small and testable, measure drops per rule, use `bpf_link`s and pinned maps to update rules without reloading

::: credit
Source: blog.cloudflare.com — "L4Drop: XDP DDoS Mitigations", "Unimog - Cloudflare's edge load balancer", "Announcing flowtrackd", "It's crowded in here!" (sk_lookup)
:::

## LoxiLB: eBPF load balancer for Kubernetes and 5G {.dense}

- **LoxiLB**: cloud-native **external** load balancer (Service `type: LoadBalancer`) for on-premises, edge and **5G** (SCTP, GTP) clusters
- Upstream: <https://github.com/loxilb-io/loxilb>, docs <https://loxilb-io.github.io/loxilbdocs/>, **Apache-2.0**; **CNCF Sandbox** since August 2024
- Datapath in **eBPF (tc and XDP)**, control plane in Go; features: L4 LB (TCP, UDP, SCTP), NAT, DSR, **conntrack**, health checks, BGP (GoBGP), firewall, HA with state sync
- Runs **in-cluster** or **outside the cluster** as a dedicated LB node; `kube-loxilb` integrates it with Kubernetes

```sh
docker run -u root --cap-add SYS_ADMIN --restart unless-stopped --privileged \
  -dit -v /dev/log:/dev/log --net=host --name loxilb ghcr.io/loxilb-io/loxilb:latest
docker exec -it loxilb loxicmd create lb 192.0.2.100 --tcp=80:8080 --endpoints=10.0.0.11:1,10.0.0.12:1
docker exec -it loxilb loxicmd get lb -o wide
```

::: tip
Check the flags against `loxicmd --help` of your version: the CLI evolves quickly.
:::

## Sockmap and sockops: socket-level acceleration {.xcode}

::: columns
::: column
Fill a sockhash when TCP connections become established

```c
struct sock_key { __u32 sip, dip, sport, dport; };

struct {
    __uint(type, BPF_MAP_TYPE_SOCKHASH);
    __uint(max_entries, 65535);  __type(key, struct sock_key);
    __type(value, __u64);
} sock_hash SEC(".maps");

SEC("sockops")
int add_established(struct bpf_sock_ops *skops)
{
    struct sock_key k = {
        .sip = skops->local_ip4,  .dip = skops->remote_ip4,
        .sport = bpf_htonl(skops->local_port),
        .dport = skops->remote_port,   /* network order */
    };
    if (skops->family != 2 /* AF_INET */) return 0;
    switch (skops->op) {
    case BPF_SOCK_OPS_ACTIVE_ESTABLISHED_CB:
    case BPF_SOCK_OPS_PASSIVE_ESTABLISHED_CB:
        bpf_sock_hash_update(skops, &sock_hash, &k, BPF_NOEXIST);
    }
    return 0;
}
```
:::
::: column
Short-circuit `sendmsg()` to the peer socket on the same host

```c
SEC("sk_msg")
int redirect_msg(struct sk_msg_md *msg)
{
    struct sock_key peer = {          /* reversed tuple */
        .sip = msg->remote_ip4, .dip = msg->local_ip4,
        .sport = msg->remote_port,
        .dport = bpf_htonl(msg->local_port),
    };
    /* into the peer's receive queue: no TCP/IP stack */
    bpf_msg_redirect_hash(msg, &sock_hash, &peer, BPF_F_INGRESS);
    return SK_PASS;   /* not found: normal path */
}
```

```sh
bpftool prog loadall sockmap.bpf.o /sys/fs/bpf/sm \
    pinmaps /sys/fs/bpf/sm_maps
bpftool cgroup attach /sys/fs/cgroup cgroup_sock_ops \
    pinned /sys/fs/bpf/sm/add_established
bpftool prog attach pinned /sys/fs/bpf/sm/redirect_msg \
    sk_msg_verdict pinned /sys/fs/bpf/sm_maps/sock_hash
```
:::
:::

::: credit
Pattern used by Merbridge. `remote_port` is in network order, `local_port` in host order
:::

## Merbridge and the service mesh question {.dense}

::: columns
::: column
### Merbridge

- Replaces the **iptables redirection** of sidecar service meshes (**Istio, Linkerd, Kuma**) with eBPF
- <https://github.com/merbridge/merbridge>, **Apache-2.0**, CNCF Sandbox
- How:
  - `cgroup/connect4` rewrites the destination to the local sidecar at `connect()`
  - **sockops + sk_msg** redirect data between the app socket and the sidecar socket on the same node
- One-line install per mesh: `kubectl apply -f deploy/all-in-one.yaml` (Istio)
:::
::: column
### Where eBPF fits in a mesh

- **Sidecar meshes** (Istio classic, Linkerd): eBPF only shortens the **redirection** path (Merbridge, Cilium sockmap)
- **Istio ambient**: per-node **ztunnel** (L4, mTLS) plus optional waypoint proxies (L7)
- **Cilium Service Mesh**: no sidecar; L3/L4 in eBPF, L7 in a **per-node Envoy**, Gateway API, mutual authentication
- Encryption, retries and L7 routing still need a **proxy**: eBPF does not terminate TLS or parse HTTP/2 at scale
:::
:::

## sk_lookup: one socket, many addresses {.xcode .xdense}

::: columns
::: column
```c
struct {
    __uint(type, BPF_MAP_TYPE_SOCKMAP);
    __uint(max_entries, 1);
    __type(key, __u32);
    __type(value, __u64);
} echo_socket SEC(".maps");

SEC("sk_lookup")
int steer_to_echo(struct bpf_sk_lookup *ctx)
{
    const __u32 zero = 0;
    struct bpf_sock *sk;
    long err;

    if (ctx->protocol != IPPROTO_TCP ||
        ctx->local_port < 7000 || ctx->local_port > 7999)
        return SK_PASS;           /* normal lookup */

    sk = bpf_map_lookup_elem(&echo_socket, &zero);
    if (!sk)
        return SK_PASS;
    err = bpf_sk_assign(ctx, sk, 0);
    bpf_sk_release(sk);
    return err ? SK_DROP : SK_PASS;
}
```
:::
::: column
- Runs when the kernel **looks up a listening socket** for a TCP SYN or UDP datagram, per **network namespace** (kernel **5.9**)
- Here, ports 7000–7999 are all served by **one** listening socket that a daemon stored in a `SOCKMAP`
- Use cases: a proxy on **every port** of many IPs without thousands of `bind()` calls; steering an IP prefix to one socket; handover between two daemons
- Attach with `bpf_program__attach_netns(prog, netns_fd)`; user space puts the socket fd in the map
- `bpf_sk_assign()` flags: `BPF_SK_LOOKUP_F_REPLACE`, `BPF_SK_LOOKUP_F_NO_REUSEPORT`
:::
:::

::: credit
Pattern from the kernel selftests (`test_sk_lookup.c`) and Cloudflare's "It's crowded in here!" article
:::

## TCP congestion control in BPF: struct_ops {.dense}

- **`struct_ops`** (kernel **5.6**) lets a BPF object implement `tcp_congestion_ops`; a complete example program is in section **XXII** (struct_ops)

```sh
bpftool struct_ops register bpf_dctcp.bpf.o /sys/fs/bpf    # LINK_DIR for .struct_ops.link
bpftool struct_ops show
sysctl net.ipv4.tcp_available_congestion_control         # ... bpf_dctcp
sysctl -w net.ipv4.tcp_congestion_control=bpf_dctcp
# or per socket: setsockopt(fd, IPPROTO_TCP, TCP_CONGESTION, "bpf_dctcp", 9)
bpftool struct_ops unregister name dctcp
```

- `SEC(".struct_ops.link")` (libbpf 1.2+) creates a **link**: the algorithm goes away when the link is destroyed (or its pin removed); with `SEC(".struct_ops")` it stays registered until `unregister`
- **sockops** can pick the algorithm **per connection**: `bpf_setsockopt(skops, SOL_TCP, TCP_CONGESTION, "bpf_dctcp", …)` — e.g. DCTCP inside the datacenter, CUBIC or BBR toward the Internet
- Use it to prototype algorithms without rebuilding the kernel; production deployments usually keep the in-kernel `cubic`/`bbr`

## TCP header options and per-connection tuning {.dense}

- **sockops** (`BPF_PROG_TYPE_SOCK_OPS`, attached to a **cgroup**) is called at TCP events: connection setup (`ACTIVE`/`PASSIVE_ESTABLISHED_CB`), RTO, retransmit, state change, RTT — the last three must be enabled with `bpf_sock_ops_cb_flags_set()`
- Per-connection tuning with `bpf_setsockopt()`: initial congestion window, `TCP_CONGESTION`, buffer sizes, `TCP_NODELAY`, RTO min, … based on destination (datacenter vs. Internet)
- **TCP header options** (kernel **5.10**): read and write **custom TCP options** from BPF
  - `BPF_SOCK_OPS_HDR_OPT_LEN_CB`: reserve space with `bpf_reserve_hdr_opt()`
  - `BPF_SOCK_OPS_WRITE_HDR_OPT_CB`: write it with `bpf_store_hdr_opt()`
  - `BPF_SOCK_OPS_PARSE_HDR_OPT_CB`: read the peer's options with `bpf_load_hdr_opt()`
  - enable with the `BPF_SOCK_OPS_*_HDR_OPT_CB_FLAG` flags
- Use cases: carry a **datacenter hint** (max delivery rate, host identity) between hosts of the same fleet, experiment with new TCP extensions without a kernel patch

::: tip
Example in the kernel tree: `tools/testing/selftests/bpf/progs/test_tcp_hdr_options.c`.
:::

## netfilter BPF programs and nftables {.dense}

- Kernel **6.4** adds `BPF_PROG_TYPE_NETFILTER`: a BPF program **is** a netfilter hook function, attached with a **bpf_link** to a family (`NFPROTO_IPV4/IPV6`), hook (`NF_INET_PRE_ROUTING`, …) and **priority**
- Context `struct bpf_nf_ctx { const struct nf_hook_state *state; struct sk_buff *skb; }`; return `NF_ACCEPT` or `NF_DROP`
- Can be ordered against iptables/nftables chains by priority, and can ask for **IP defragmentation** before it runs (`BPF_F_NETFILTER_IP_DEFRAG`, 6.6)
- Conntrack from BPF: kfuncs `bpf_skb_ct_lookup()`, `bpf_xdp_ct_lookup()`, `bpf_ct_insert_entry()`, … (5.16+) let XDP and tc programs **read and create conntrack entries**: a hybrid fast path with nftables as slow path
- **nftables flowtables** (`flow offload`) are the non-BPF fast path inside netfilter: compare before writing an XDP forwarder

```sh
bpftool net show            # lists netfilter BPF links, tcx, xdp, flow_dissector
bpftool link show           # type netfilter: pf, hook, prio
nft list hooks              # recent nftables: every function registered on each hook
```

## Packet tracing tools: overview {.dense .tight}

| Tool | Upstream / license | What it answers | How |
|---|---|---|---|
| **pwru** | <https://github.com/cilium/pwru>, Apache-2.0 + GPL-2.0 BPF | Which **kernel functions** does my packet go through, and where is it dropped? | kprobes (kprobe-multi) on every function taking an `sk_buff`, pcap-style filter compiled to BPF |
| **Retis** | <https://github.com/retis-org/retis>, GPL-2.0 (Red Hat) | Same, plus **netfilter**, **conntrack**, **OVS** and drop reasons, with **packet tracking** across clones and encapsulations | collectors on probes and tracepoints, events saved then sorted offline |
| **ipftrace2** | <https://github.com/YutaroHayakawa/ipftrace2>, see its LICENSE | Function trace of packets carrying a given **`skb->mark`** | mark packets with nftables/iptables, trace them |
| **xdpdump** | xdp-tools, GPL-2.0 | What did my **XDP program** see and decide? | fentry/fexit around the XDP program |
| **tcpdump** | libpcap | What crosses the **packet socket tap**? | `AF_PACKET`: after XDP and ingress tc, before egress tc |
| **dropwatch / `perf`** | kernel tools | Where are packets dropped? | `skb:kfree_skb` tracepoint with **drop reason** (5.17+) |

::: tip
tcpdump never sees packets dropped by XDP and sees ingress packets **after** tc ingress rewrote them: use xdpdump for XDP, pwru or Retis for everything else.
:::

## pwru: "packet, where are you?" {.xcode}

- Single static binary (or container `docker.io/cilium/pwru`), needs kernel **≥ 5.3** (`--output-skb` ≥ 5.9), BTF, root

```sh
# Follow TCP traffic to one host, print the 5-tuple at each function
sudo pwru --output-tuple 'dst host 1.1.1.1 and tcp dst port 443'

# Only functions matching a regex (RE2), with kernel stack on each hit
sudo pwru --filter-func '.*(nf|ip_rcv|kfree).*' --output-stack 'icmp'

# Follow the skb even after its headers change (NAT, encapsulation)
sudo pwru --filter-track-skb --output-meta 'host 10.0.0.5'

# Write to a file for later analysis
sudo pwru --output-tuple --output-file trace.txt 'tcp port 8080'
```

- Output: one line per (skb, function) with process, netns, mark, interface, length, tuple; the **last function** before `kfree_skb_reason` usually names the culprit (netfilter rule, route lookup, policy)
- Recent versions can also trace **XDP programs** (`--filter-trace-xdp`); `--filter-track-skb` follows a packet by skb address through NAT, encapsulation or encryption

::: credit
Flags from the pwru README and `pwru --help`; they evolve between releases, check your version
:::

## Retis: tracing with packet tracking {.code}

```sh
# Collect skb events, drops (with reasons) and conntrack info, save to a file
sudo retis collect -c skb,skb-drop,ct -o events.json

# Add tracking so that events of the same packet can be grouped
sudo retis collect -c skb-tracking,skb,skb-drop --probe tp:skb:kfree_skb -o

# Probe a specific function or tracepoint, with a packet filter
sudo retis collect -c skb -p kprobe:ip_rcv -f 'tcp port 443'

# Offline analysis
retis sort --format multi-line          # group events per packet
retis print events.json
retis pcap --probe tp:net:net_dev_start_xmit -o out.pcap   # extract a pcap
```

- Packaged for Fedora/RHEL (`dnf install retis`), container image `quay.io/retis/retis`
- Collectors: `skb`, `skb-drop`, `skb-tracking`, `ct`, `nft` (which nftables rule matched), `ovs` (OVS upcalls and flows), `dev`, `ns`
- Particularly strong for **OpenShift/OVN-Kubernetes/OVS** troubleshooting

::: credit
Commands from the Retis documentation (retis.readthedocs.io); verify flags with `retis collect --help`
:::

## bpftrace networking one-liners {.code}

```sh
# Drops per reason (kernel 5.17+); bpftrace >= 0.21 uses args.x, older args->x
sudo bpftrace -e 'tracepoint:skb:kfree_skb { @[args.reason] = count(); }'

# Drops per kernel stack (who freed the packet)
sudo bpftrace -e 'tracepoint:skb:kfree_skb { @[kstack(5)] = count(); }'

# TCP retransmissions per destination port
sudo bpftrace -e 'tracepoint:tcp:tcp_retransmit_skb { @[args.dport] = count(); }'

# TCP state changes (connect, close, resets)
sudo bpftrace -e 'tracepoint:sock:inet_sock_set_state
  /args.protocol == 6/ { printf("%s %d -> %d\n", comm, args.oldstate, args.newstate); }'

# XDP programs that returned XDP_ABORTED or a bad action
sudo bpftrace -e 'tracepoint:xdp:xdp_exception { @[args.ifindex, args.act] = count(); }'

# Who opens outgoing TCP connections
sudo bpftrace -e 'kprobe:tcp_connect { @[comm] = count(); }'

# Bytes sent per process (tcp_sendmsg size argument)
sudo bpftrace -e 'kprobe:tcp_sendmsg { @bytes[comm] = sum(arg2); }'
```

- bpftrace ships ready-made tools as well: `tcpconnect.bt`, `tcpaccept.bt`, `tcpretrans.bt`, `tcpdrop.bt`, `tcplife.bt` (BCC has the same names in Python, with more options)

## Comparing the filtering layers {.xdense .tight}

| | **iptables** | **nftables** | **tc-BPF / tcx** | **XDP** |
|---|---|---|---|---|
| Position | netfilter hooks | netfilter hooks | Device ingress/egress, before/after netfilter | Driver RX, **before** skb allocation |
| Directions | In, out, forward | In, out, forward | Ingress **and egress** | **Ingress only** (TX via `XDP_TX`/redirect) |
| Rule model | Linear chains, one rule after another | Sets, maps, verdict maps (hash lookups) | Arbitrary program + maps | Arbitrary program + maps |
| Conntrack / NAT | Built in | Built in, flowtables | Do it yourself (or conntrack kfuncs) | Do it yourself (or conntrack kfuncs) |
| Per-packet cost | Grows with rule count | Near constant with sets | Low | Lowest (no skb) |
| Context | skb, socket, cgroup, conntrack | Same | skb, cgroup id, socket, metadata | Raw frame, RX queue, (kfunc) metadata |
| Updates | Full table replace (`iptables-restore`) | Atomic transactions | Map updates, atomic program replace | Map updates, atomic program replace |
| Tooling | Ubiquitous | Standard on modern distros | `tc`, `bpftool`, libbpf | `ip`, `xdp-loader`, libxdp |
| Best for | Legacy setups | Host firewall, NAT, general policy | Container/K8s datapath, egress shaping, NAT in BPF | DDoS drop, L4 LB, forwarding, AF_XDP |

## Choosing a hook: decision guide {.dense}

::: columns
::: column
| You need to… | Use |
|---|---|
| Drop attack traffic at line rate | **XDP** (native), or `xdp-filter` |
| Load-balance L4 at the edge | **XDP** (Katran, Unimog design, LoxiLB) |
| Deliver packets to a user-space engine | **AF_XDP** |
| Kubernetes Services without kube-proxy | **cgroup sock_addr** + tc/XDP (Cilium, Calico) |
| Pod networking with low overhead | **tcx** + **netkit** |
| Rate-limit egress per pod | tc egress + **EDT** + fq |
:::
::: column
| You need to… | Use |
|---|---|
| Speed up local proxies / sidecars | **sockops + sk_msg** |
| Serve many IPs/ports with one socket | **sk_lookup** |
| Firewall with conntrack and rich rules | **nftables** (+ netfilter BPF for custom matches) |
| Per-cgroup accounting or blocking | **cgroup_skb** |
| Custom congestion control | **struct_ops** |
| Find where a packet is dropped | **pwru**, **Retis**, `skb:kfree_skb` |
:::
:::

::: warn
Do not rebuild nftables in XDP for a host firewall: you lose conntrack, NAT, logging and the admin tooling. Use XDP for the **hot, simple** part (drop, forward) and keep the rest in the stack.
:::

## Troubleshooting XDP and tc programs (1/2) {.code}

```sh
# What is attached where?
ip -d link show dev eth0          # "prog/xdp id 42" or xdpgeneric / xdpoffload
bpftool net show dev eth0         # xdp, tcx, tc, netkit, flow_dissector, netfilter
tc filter show dev eth0 ingress   # classic cls_bpf filters (clsact)
tc filter show dev eth0 egress
bpftool cgroup tree               # cgroup_skb, sock_addr, sockops programs
bpftool prog show id 42 --pretty  # run_time_ns/run_cnt if stats are enabled

# Is native XDP supported by the driver?
ethtool -i eth0                   # driver name and version
ip link set dev eth0 xdpdrv obj prog.o sec xdp   # fails if unsupported

# Driver counters
ethtool -S eth0 | grep -i xdp     # names are driver-specific (rx_xdp_drop, xdp_redirect, ...)

# Program errors
bpftrace -e 'tracepoint:xdp:xdp_exception { @[args.act] = count(); }'
sudo xdp-monitor                  # redirect errors, exceptions per CPU

# Per-program run time (adds overhead while enabled)
sysctl -w kernel.bpf_stats_enabled=1
```

## Troubleshooting XDP and tc programs (2/2) {.xdense .tight}

| Symptom | Likely cause | Check / fix |
|---|---|---|
| `xdpdrv` attach fails | Driver without native XDP, or unsupported configuration (MTU, LRO, too many queues) | `ethtool -i`, driver docs; reduce MTU or use an `xdp.frags` program; `ethtool -K eth0 lro off` |
| XDP attached but no packets seen | Program on the wrong device (bond/VLAN vs. physical), or generic mode on a virtual device | Attach to the physical NIC; check `ip -d link` |
| Packets dropped after `XDP_REDIRECT` | Target device has no `ndo_xdp_xmit` (needs XDP loaded on the target for some drivers, e.g. veth) | `xdp-monitor`, load an `XDP_PASS` program on the target |
| Throughput lower with XDP | Generic mode, or packets spread on one queue | Native mode, check RSS (`ethtool -x`), IRQ affinity |
| Wrong checksums after rewrite | XDP has no checksum offload help | Incremental update with `bpf_csum_diff()`; in tc use `bpf_l3_csum_replace()` / `bpf_l4_csum_replace()` |
| tcpdump does not show the packets | XDP dropped or redirected them before the tap | `xdpdump`, counters in a map |
| tc program "disappears" | Another tool replaced the clsact filter | Use **tcx** links (owned, ordered) |
| GRO/GSO surprises in tc | tc sees aggregated skbs up to 64 KiB (or BIG TCP) | Use `skb->gso_segs`, `bpf_skb_adjust_room()` with GSO flags |

## Performance: what the numbers say {.dense}

- **XDP paper** (Høiland-Jørgensen et al., CoNEXT 2018, "The eXpress Data Path"): XDP drops up to **24 Mpps per core** on the test hardware, scaling with cores; DPDK was faster per core, but XDP kept the kernel stack and security model
- Rough cost order per packet, cheapest first: **XDP drop** < XDP forward/redirect < **AF_XDP zero-copy** < **tc-BPF** (skb allocated) < netfilter with many rules < user-space proxy
- **Socket-level LB** removes per-packet NAT work for east-west Service traffic: the gain is in **CPU and latency**, more than raw throughput
- **Always measure your own setup**:
  - `xdp-bench` for XDP on a lab link
  - `bpftool prog profile` or `kernel.bpf_stats_enabled` for program cost
  - `perf top` to see the stack functions
  - `iperf3`/`netperf` for throughput and latency **between two lab machines**

::: warn
Vendor benchmark numbers depend on NIC, CPU, packet size and driver version: do not copy them into sizing documents without re-testing.
:::

## Networking ecosystem: summary {.dense .tight}

| Category | Projects |
|---|---|
| Libraries and tools | libbpf, **libxdp / xdp-tools**, bpftool, iproute2 (`ip`, `tc`), cilium/ebpf (Go), aya (Rust) |
| Learning | **xdp-tutorial**, kernel `samples/bpf` and selftests, Cilium "BPF and XDP Reference Guide" |
| Kubernetes data planes | **Cilium** (+ Hubble), **Calico eBPF**, Merbridge, LoxiLB, GKE Dataplane V2 (Cilium) |
| Load balancers | **Katran**, Cloudflare **Unimog**, LoxiLB, Cilium standalone L4LB |
| DDoS / filtering | XDP filters, `xdp-filter`, Cloudflare L4Drop, netfilter BPF |
| User-space fast path | **AF_XDP**: DPDK `af_xdp` PMD, OVS `afxdp`, Suricata |
| Transport | `struct_ops` congestion control, sockops tuning, TCP header options |
| Troubleshooting | **pwru**, **Retis**, ipftrace2, xdpdump, bpftrace, `skb:kfree_skb` drop reasons |

# XX. Observability, Tracing and Profiling

## Why eBPF changed Linux observability {.dense .tight}

| Approach | How it works | Limits | Where eBPF helps |
|---|---|---|---|
| **Counters** (`/proc`, `vmstat`, `iostat`, `sar`) | Kernel-maintained totals and averages | No distribution, no per-event detail, no "who" | Histograms and per-PID/cgroup breakdowns computed in kernel |
| **ftrace / tracefs** | Static and dynamic trace events, text in a ring buffer | Fixed formats, limited filtering and aggregation | Programmable filters, maps, stacks, custom output |
| **perf** | Sampling and event counting, records to `perf.data` | Post-processing of large files in user space | In-kernel aggregation (`perf stat -b`, off-CPU, lock contention) |
| **SystemTap** | Script compiled into a **kernel module** | Module build at run time, crash risk, out-of-tree | Verified programs, no module, CO-RE binaries |
| **DTrace** (Solaris, BSD, macOS; Linux port by Oracle) | D scripts in a kernel VM | Little adoption on mainline Linux | bpftrace offers the same model on mainline kernels |

::: tip
The key property: **aggregate in the kernel, copy only the summary**. A latency histogram of a million I/Os costs a few hundred bytes of map memory and a single read from user space.
:::

## The eBPF observability ecosystem at a glance {.image}

![](diagrams/h-ecosystem.svg)

## Tools by subsystem {.image}

![](diagrams/h-subsystem-map.svg)

::: credit
Layout inspired by Brendan Gregg's "Linux bcc/BPF Tracing Tools" diagram (<https://www.brendangregg.com/ebpf.html>); redrawn for this deck with BCC/libbpf-tools names.
:::

## Methodology: the USE method with eBPF {.dense .tight}

For every **resource**, check **U**tilization, **S**aturation and **E**rrors (Brendan Gregg, <https://www.brendangregg.com/usemethod.html>).

| Resource | Utilization | Saturation | Errors |
|---|---|---|---|
| **CPU** | `mpstat -P ALL 1`, `profile` | `runqlat`, `runqlen`, `runqslower` | `perf stat` (machine checks are outside BPF) |
| **Memory** | `free -m`, `vmstat 1` | `drsnoop` (direct reclaim), `vmstat` `si/so` | `oomkill`, allocation failures with `trace` |
| **Disks** | `iostat -xz 1`, `biotop` | `biolatency -Q` (queue time), `biosnoop -Q` | `trace 't:block:block_rq_complete ...'` on `error` |
| **File systems** | `filetop`, `vfsstat` | `ext4slower`, `xfsslower`, `fileslower` | `opensnoop -x` (failed opens) |
| **Network** | `sar -n DEV 1`, `tcptop` | `tcpretrans`, `tcpsynbl` (SYN backlog), `softirqs` | `tcpretrans`, `tcpdrop` |
| **Locks** | `klockstat` (libbpf-tools), `perf lock contention -b` | same tools: wait time | deadlock detection: `deadlock` (BCC) |

## Methodology: RED and the first 60 seconds {.dense}

::: columns
::: column
### RED for services

- **R**ate, **E**rrors, **D**uration of each request
- eBPF gets them **without code changes**: socket and TLS probes (OBI/Beyla, Pixie, Kyanos), or USDT/uprobes in the server
- Duration as a **histogram**, never only an average

### Rules of thumb

- Start broad (system-wide), then narrow down (PID, cgroup, function)
- Prefer **tracepoints** (stable ABI) over kprobes (internal functions that change between kernels)
- Prefer **aggregation** over per-event output on hot paths
:::
::: column
### The first 60 seconds with BCC

```sh
execsnoop      # short-lived processes?
opensnoop      # files opened, and failures
ext4slower 10  # slow file system operations (or xfsslower)
biolatency -m  # disk I/O latency distribution
biosnoop       # each disk I/O, with PID and latency
cachestat 1    # page cache hit ratio
tcpconnect     # outgoing TCP connections
tcpaccept      # incoming TCP connections
tcpretrans     # TCP retransmits
runqlat -m     # CPU scheduler queue latency
profile -F 99  # on-CPU stack sampling
```

Adapted from Brendan Gregg's BCC checklist (`docs/tutorial.md` in the BCC repository).
:::
:::

## Installing the tool suites {.dense .tight}

| Distribution | BCC tools (Python) | libbpf-tools (CO-RE) | bpftrace |
|---|---|---|---|
| **Debian / Ubuntu** | `apt install bpfcc-tools` → `/usr/sbin/<tool>-bpfcc` | not packaged everywhere: build from `bcc/libbpf-tools` | `apt install bpftrace`; tools as `/usr/sbin/<tool>.bt` |
| **Fedora / RHEL / Rocky** | `dnf install bcc-tools` → `/usr/share/bcc/tools/<tool>` | `dnf install libbpf-tools` → `/usr/sbin/bpf-<tool>` | `dnf install bpftrace`; tools in `/usr/share/bpftrace/tools/` |
| **Arch** | `pacman -S bcc-tools` | build from source | `pacman -S bpftrace` |
| **Any (containers)** | build from source (needs LLVM + kernel headers or BTF) | static binaries built from source | AppImage / static binary from GitHub releases |

```sh
# Build libbpf-tools from the BCC repository (clang, libelf, zlib needed)
git clone --recurse-submodules https://github.com/iovisor/bcc
make -C bcc/libbpf-tools -j"$(nproc)"      # one binary per tool: ./execsnoop, ./biolatency...
```

::: warn
Ubuntu installs the BCC tools with a **`-bpfcc` suffix** (`execsnoop-bpfcc`), RHEL with a **`bpf-` prefix** for the libbpf versions (`bpf-execsnoop`). Examples in this section use the upstream names.
:::

## BCC tools vs. libbpf-tools {.dense .tight}

| | BCC tools (bcc/tools, Python) | libbpf-tools (bcc/libbpf-tools, C) |
|---|---|---|
| Language | Python front end + C embedded as a string | C loader + `*.bpf.c`, libbpf skeleton |
| Compilation | **At every start**, by LLVM/Clang on the target | **Once**, at build time (CO-RE) |
| Target dependencies | Python, LLVM/Clang libraries (~100+ MB), kernel headers or BTF | `libelf`, `zlib`; kernel **BTF** (`/sys/kernel/btf/vmlinux`) |
| Start-up time and memory | Seconds, tens of MB (compiler in memory) | Milliseconds, a few MB |
| Kernel portability | Recompiles against the running kernel | CO-RE relocations; BTFHub files for kernels without BTF |
| Coverage | Largest catalog (100+ tools), language tools (`ucalls`...) | Most system tools ported; some only here (`klockstat`, `fsdist`, `fsslower`, `cpufreq`, `ksnoop`) |
| Best for | Workstations, quick hacks, prototyping | Production, containers, embedded, Android |

::: tip
Both are maintained in the same repository: <https://github.com/iovisor/bcc> (Apache-2.0). Options are usually identical (`-p PID`, `-t`, `-m`, interval and count arguments); check `--help`, since a few differ.
:::

## Catalog (1/9): processes {.dense .tight}

| Tool | Answers | Example |
|---|---|---|
| **execsnoop** | Which processes are started (`execve`), with arguments and return code? Catches short-lived processes that `top` misses | `execsnoop -t -x` (timestamps, include failed exec) |
| **exitsnoop** | Which processes exit, how long they lived, exit code or signal? | `exitsnoop -x` (only non-zero exits) |
| **killsnoop** | Who sends signals to whom (`kill()`), and with which result? | `killsnoop -x` (failed only) |
| **threadsnoop** | Which threads are created (`pthread_create`), by which process? | `threadsnoop` |
| **pidpersec** | How many new processes per second? | `pidpersec` |
| **capable** | Which capability checks (`cap_capable()`) happen, and are they allowed? Useful to write minimal capability sets | `capable -v` |
| **syscount** | Which system calls, how often and how slow? | `syscount -P -L` (per process, with latency) |
| **statsnoop** | Which `stat()`-family calls, on which paths? | `statsnoop -x` |

```sh
# Example: what does "make" really run?
execsnoop -t -n make
```

## Catalog (2/9): files and the VFS {.dense .tight}

| Tool | Answers | Example |
|---|---|---|
| **opensnoop** | Which files are opened, by whom, with which result? (config files, failed lookups) | `opensnoop -x -p 1234` |
| **filelife** | Which files are created and deleted shortly after (temporary files)? | `filelife` |
| **fileslower** | Which synchronous file reads/writes are slower than N ms (VFS level)? | `fileslower 10` |
| **filetop** | Which files are read and written the most? (`top` for files) | `filetop -C 5` |
| **vfsstat** | How many VFS reads, writes, opens, creates, fsyncs per second? | `vfsstat 1` |
| **vfscount** | Which VFS functions are called, and how often? | `vfscount` |
| **dcsnoop** / **dcstat** | Directory entry cache lookups and misses | `dcstat 1` |
| **mountsnoop** | Which `mount()`/`umount()` calls happen (containers starting)? | `mountsnoop` |

::: tip
`opensnoop -x` alone often solves "it does not find its configuration": it shows every path tried and the `ENOENT` returned.
:::

## Catalog (3/9): page cache and file systems {.dense .tight}

| Tool | Answers | Example |
|---|---|---|
| **cachestat** | Page cache hits, misses, dirty pages, hit ratio | `cachestat 1` |
| **cachetop** | Same, per process | `cachetop 5` |
| **ext4slower** / **xfsslower** / **btrfsslower** / **nfsslower** / **zfsslower** | Which file system operations (read, write, open, fsync) are slower than N ms? | `ext4slower 10` |
| **ext4dist** / **xfsdist** / **btrfsdist** / **nfsdist** / **zfsdist** | Latency histogram per operation type | `ext4dist -m 10 1` |
| **fsslower** / **fsdist** (libbpf-tools) | One tool for several file systems | `fsslower -t ext4 10`, `fsdist -t xfs` |
| **readahead** (libbpf-tools) | Are read-ahead pages used, or wasted? | `readahead -d 10` |

::: tip
File system latency is what applications feel; disk latency is what devices deliver. Compare `ext4dist` with `biolatency`: if the file system is slow while disks are fast, look at locks, page cache and journaling.
:::

## Catalog (4/9): block I/O {.dense .tight}

| Tool | Answers | Example |
|---|---|---|
| **biolatency** | Distribution of block I/O latency (device time; `-Q` adds OS queue time) | `biolatency -m -D 10 1` (ms, per disk) |
| **biosnoop** | Each I/O: PID, comm, disk, R/W, sector, size, latency | `biosnoop -Q` |
| **biotop** | Which processes do the most disk I/O? | `biotop -C 5` |
| **bitesize** | Distribution of I/O sizes, per process | `bitesize` |
| **biopattern** | Random or sequential access, per disk | `biopattern 1` |
| **biostacks** (libbpf-tools) | Kernel stacks that issue I/O, with latency | `biostacks` |
| **mdflush** | MD RAID flush events | `mdflush` |

```text
# biolatency -m        (example output: a bimodal disk)
     msecs               : count     distribution
         0 -> 1          : 1785     |****************************************|
         2 -> 3          : 37       |                                        |
         4 -> 7          : 12       |                                        |
         8 -> 15         : 408      |*********                               |
```

Two modes: cache or SSD hits around 1 ms, and a second population near 10 ms (rotational or throttled I/O). An **average** (~3 ms) would describe neither.

## Catalog (5/9): CPU and scheduler {.dense .tight}

| Tool | Answers | Example |
|---|---|---|
| **profile** | Where is CPU time spent? Timed sampling of user + kernel stacks | `profile -F 99 -f 30 > out.folded` |
| **runqlat** | How long do threads wait in the run queue before running? | `runqlat -m 10 1` |
| **runqlen** | How many threads are queued per CPU? | `runqlen -C 10 1` |
| **runqslower** | Which threads waited more than N µs? (who was delayed, by whom) | `runqslower 10000` |
| **cpudist** | How long does a thread run on CPU per time slice? (`-O`: off-CPU time) | `cpudist -m 10 1` |
| **offcputime** | Where are threads **blocked** (I/O, locks, sleep), with stacks? | `offcputime -f -p 1234 30` |
| **wakeuptime** | Who wakes up blocked threads, with stacks? | `wakeuptime -p 1234 30` |
| **offwaketime** | Off-CPU stack + waker stack combined | `offwaketime -f 30` |

## Catalog (6/9): CPU, interrupts, hardware events {.dense .tight}

| Tool | Answers | Example |
|---|---|---|
| **softirqs** | Time spent in soft interrupts (net RX/TX, timers, RCU...) | `softirqs -d 10 1` (histograms) |
| **hardirqs** | Time spent in hardware interrupt handlers, per IRQ | `hardirqs -d 10 1` |
| **llcstat** | Last-level cache references and misses per process (PMC sampling) | `llcstat 10` |
| **cpuunclaimed** | Idle CPUs while threads wait on other CPUs (load balancing issues) | `cpuunclaimed 1` |
| **cpufreq** (libbpf-tools) | CPU frequency observed when samples are taken | `cpufreq -d 10` |
| **klockstat** (libbpf-tools) | Kernel mutex wait and hold times, with call sites | `klockstat -d 10` |
| **criticalstat** | Long sections with interrupts or preemption disabled (needs a kernel with the preempt/irq-off tracepoints) | `criticalstat` |

::: warn
`llcstat` and other PMC tools need **hardware** performance counters: they are often missing in virtual machines and some clouds (`perf list hw` shows what is available).
:::

## Catalog (7/9): memory {.dense .tight}

| Tool | Answers | Example |
|---|---|---|
| **memleak** | Outstanding allocations (not freed after N s) with stacks: user `malloc`/`free` with `-p`, or kernel `kmalloc`/page allocations without | `memleak -p 1234 -a 10` |
| **oomkill** | Each OOM kill: victim, trigger process, memory state | `oomkill` |
| **slabratetop** | Kernel slab allocation rate per cache | `slabratetop -C 5` |
| **drsnoop** | Direct reclaim events: which processes stall to free memory, for how long | `drsnoop -T` |
| **shmsnoop** | System V shared memory calls | `shmsnoop` |
| **numamove** (libbpf-tools) | NUMA page migrations and their latency | `numamove` |
| **compactsnoop** | Memory compaction events and their latency | `compactsnoop -T` |

::: warn
`memleak` probes **every** allocation: on a busy process the overhead can reach tens of percent. Use it for a short time, or use `--sample-rate` / `-z` (min size) to reduce it.
:::

## Catalog (8/9): networking {.dense .tight}

| Tool | Answers | Example |
|---|---|---|
| **tcpconnect** / **tcpaccept** | Active (outgoing) and passive (incoming) TCP connections with PID | `tcpconnect -t`, `tcpaccept -t` |
| **tcpconnlat** | Latency of outgoing connection setup (SYN → established) | `tcpconnlat 1` (only above 1 ms) |
| **tcplife** | Each closed session: PID, addresses, bytes TX/RX, duration | `tcplife -w` |
| **tcpstates** | Each TCP state transition, with time in the previous state | `tcpstates -t` |
| **tcpretrans** | Retransmits (and tail loss probes with `-l`), with addresses and state | `tcpretrans -c` (count per flow) |
| **tcprtt** | RTT distribution, filterable by address/port | `tcprtt -i 1 -d 10 -m` |
| **tcptop** | Top TCP flows by throughput, per process | `tcptop -C 5` |
| **tcpdrop** | Packets dropped by the TCP stack, with kernel stack | `tcpdrop` |
| **tcpsynbl** | SYN backlog length (listen queue saturation) | `tcpsynbl` |
| **solisten** / **bindsnoop** | Which processes listen or bind on which port | `bindsnoop` |

## Catalog (9/9): network names, TLS and more {.dense .tight}

| Tool | Answers | Example |
|---|---|---|
| **gethostlatency** | DNS resolution latency through libc (`getaddrinfo`, `gethostbyname`) | `gethostlatency` |
| **sslsniff** | Plaintext data passed to OpenSSL / GnuTLS / NSS read and write functions | `sslsniff -p 1234` |
| **netqtop** | Packets and sizes per NIC queue | `netqtop -n eth0 -i 1` |
| **sofdsnoop** | File descriptors passed over Unix sockets | `sofdsnoop` |
| **tcpsubnet** | TCP traffic summarized by subnet | `tcpsubnet` |
| **tcptracer** | TCP connect, accept and close events, with PID and addresses | `tcptracer -t` |

::: warn
**`sslsniff` shows decrypted TLS traffic**: passwords, tokens, personal data. It reads user memory through uprobes on the TLS library, so it does not work with statically linked or Go-native TLS (`crypto/tls`). Treat its output as **secret**, run it only on systems you own, and follow your data-protection rules (GDPR in Europe).
:::

## Language runtimes: the `u*` tools {.dense .tight}

Built on **USDT probes** compiled into the runtimes (see the USDT slides). Debian/Ubuntu also ship per-language wrappers (`pythoncalls-bpfcc`, `javagc-bpfcc`, `rubyobjnew-bpfcc`...).

| Tool | Answers | Languages (-l) | Example |
|---|---|---|---|
| **ucalls** | Method call counts and latency (`-L`), system calls (`-S`) | java, perl, php, python, ruby, tcl | `ucalls -l python -L 1234` |
| **uflow** | Method entry/exit flow, indented (very verbose) | java, perl, php, python, ruby, tcl | `uflow -l ruby 1234` |
| **ugc** | Garbage collection events and duration | java, node, python, ruby | `ugc -l java 1234` |
| **uobjnew** | Object allocations by class, with counts and bytes | c, java, ruby, tcl | `uobjnew -l java 1234` |
| **ustat** | Per-process summary: method calls, GCs, object allocations, threads | all of the above | `ustat 1` |
| **uthreads** | Thread creation in the runtime (Java threads, pthreads) | c, java, none | `uthreads -l java 1234` |
| **javagc** (libbpf-tools) | JVM GC pauses | java | `javagc -p 1234` |

::: tip
Most of these probes are **disabled at build time** in distribution packages (Python, Ruby; Node.js removed its probes in 2022) or need a JVM flag (`-XX:+ExtendedDTraceProbes` for method probes). Check with `tplist -l <binary>` first.
:::

## Multi-tools (1/2): count, time, stack {.dense .tight}

| Tool | Answers | Example |
|---|---|---|
| **funccount** | How often are these functions / tracepoints / USDT probes called? Wildcards allowed | `funccount 'vfs_*'`, `funccount -i 1 't:sched:sched_*'` |
| **funclatency** | Latency histogram of a kernel or user function | `funclatency -u vfs_read`, `funclatency -m c:getaddrinfo` |
| **funcslower** | Calls slower than a threshold, with arguments | `funcslower -m 10 vfs_write` |
| **funcinterval** | Interval between two calls of the same function | `funcinterval -m submit_bio` |
| **stackcount** | Which stacks lead to this function or event? | `stackcount -P submit_bio` |

```sh
# Who calls submit_bio(), per process, as folded stacks for a flame graph?
stackcount -P -f submit_bio > submit_bio.folded
# Which user-space paths call malloc() in this process?
stackcount -p 1234 c:malloc
```

## Multi-tools (2/2): trace and argdist {.xdense}

::: columns
::: column
### `trace`: print events, printf-style

```sh
# Tracepoint with fields
trace 't:block:block_rq_complete \
       "sectors=%d", args->nr_sector'
# Kernel function, filter on return value
trace 'r::do_sys_openat2 (retval < 0) \
       "open failed: %d", retval'
# User function in libc
trace 'p:c:open "%s", arg1'
# With kernel and user stacks
trace -K -U 'p::tcp_retransmit_skb'
```

- `p:` probe, `r:` return probe, `t:` tracepoint, `u:` USDT
- `arg1`..`argN`, `retval`, tracepoint fields with `args->`
:::
::: column
### `argdist`: distribution of arguments

```sh
# Histogram of malloc() request sizes in a process
argdist -p 1234 -H \
  'p:c:malloc(size_t size):size_t:size'
# Count of write() sizes, system-wide
argdist -C \
  't:syscalls:sys_enter_write():int:args->count'
# Distribution of vfs_read() return values (bytes read)
argdist -H 'r::vfs_read():int:$retval'
```

- `-H` histogram, `-C` frequency count
- Syntax: `type:library:function(signature)` then `:value_type:expression[:filter]`
- More complex logic: switch to bpftrace
:::
:::

## From stacks to flame graphs {.xdense}

::: columns
::: column
### On-CPU

```sh
profile -F 99 -f 30 > oncpu.folded      # 99 Hz, all CPUs, 30 s
git clone https://github.com/brendangregg/FlameGraph
FlameGraph/flamegraph.pl oncpu.folded > oncpu.svg
```

### Off-CPU (blocked time)

```sh
offcputime -f -p "$(pgrep -nx mysqld)" 30 > offcpu.folded
FlameGraph/flamegraph.pl --color=io --title="Off-CPU" \
    --countname=us offcpu.folded > offcpu.svg
```
:::
::: column
### Reading a flame graph

- x axis: **population** sorted alphabetically, **not time**
- width = number of samples (or microseconds blocked)
- y axis: stack depth, the leaf (running function) on top
- Look for **wide plateaus** at the top

### Alternatives

- `inferno` (Rust port of FlameGraph)
- <https://www.speedscope.app> (interactive, reads folded stacks)
- `perf script | stackcollapse-perf.pl` for `perf record` data
:::
:::

::: warn
Broken stacks are the main pitfall: binaries built **without frame pointers** (`-fomit-frame-pointer`, the default at `-O2` on x86-64 in many distributions) give one-frame user stacks. Fedora (38+) and Ubuntu (24.04+) now build packages **with** frame pointers.
:::

## bpftrace tools shipped with bpftrace {.dense .tight}

The bpftrace repository ships ~30 tools in `tools/` (also packaged), mostly ports of the BCC classics, each a short readable script:

| Area | Tools (`*.bt`) |
|---|---|
| Processes, syscalls | `execsnoop`, `killsnoop`, `pidpersec`, `syscount`, `threadsnoop`, `capable`, `setuids`, `naptime` |
| Files | `opensnoop`, `statsnoop`, `syncsnoop`, `vfscount`, `vfsstat`, `writeback`, `dcsnoop` |
| Disks | `biolatency`, `biosnoop`, `biostacks`, `bitesize` |
| CPU, scheduler | `runqlat`, `runqlen`, `cpuwalk`, `loads` |
| Memory | `oomkill` |
| Network | `tcpaccept`, `tcpconnect`, `tcpdrop`, `tcplife`, `tcpretrans`, `tcpsynbl`, `gethostlatency` |
| Shell | `bashreadline` |

```sh
bpftrace /usr/share/bpftrace/tools/biolatency.bt     # Fedora/RHEL path
biolatency.bt                                        # Debian/Ubuntu: installed in /usr/sbin
```

::: tip
Each `.bt` tool is 10–50 lines: they are the best **teaching material** to learn bpftrace. Each has an `*_example.txt` file with sample output and explanations.
:::

## bpftrace cheat sheet: probes and built-ins {.xdense .tight}

::: columns
::: column
| Probe | Example |
|---|---|
| `tracepoint:` / `t:` | `t:syscalls:sys_enter_openat` |
| `rawtracepoint:` | `rawtracepoint:sched_switch` |
| `kprobe:` / `kretprobe:` | `kprobe:vfs_read`, `kretprobe:vfs_read` |
| `kfunc:` / `kretfunc:` (fentry, BTF) | `kfunc:vfs_read` (newer: `fentry:`) |
| `uprobe:` / `uretprobe:` | `uprobe:/bin/bash:readline` |
| `usdt:` | `usdt:/usr/bin/python3:python:function__entry` |
| `profile:` | `profile:hz:99` (all CPUs) |
| `interval:` | `interval:s:1` (one CPU) |
| `software:` / `hardware:` | `software:page-faults:100`, `hardware:cache-misses:1000000` |
| `watchpoint:` | `watchpoint:0x10000000:8:rw` |
| `iter:` | `iter:task` (BPF iterators, 5.8+) |
| `BEGIN` / `END` | start and end of the script |
:::
::: column
| Built-in | Meaning |
|---|---|
| `pid`, `tid`, `uid`, `comm`, `cpu` | process, thread, user, name, CPU |
| `nsecs`, `elapsed` | timestamp, time since start (ns) |
| `kstack`, `ustack` | kernel / user stack |
| `arg0`..`argN`, `retval` | kprobe/uprobe arguments, return value |
| `args` | tracepoint / kfunc arguments (struct) |
| `cgroup`, `curtask` | cgroup ID, `struct task_struct *` |
| `$1`, `$2` | positional parameters of the script |

| Map function | Result |
|---|---|
| `count()`, `sum(x)`, `avg(x)`, `min(x)`, `max(x)`, `stats(x)` | aggregates |
| `hist(x)`, `lhist(x, min, max, step)` | log2 / linear histogram |
| `delete(@m[k])`, `clear(@m)`, `print(@m)` | map management |
| `str()`, `ksym()`, `usym()`, `ntop()` | string, symbol, IP address |
:::
:::

## bpftrace cheat sheet: one-liners (1/2) {.dense .code}

```sh
# List probes (wildcards) and show a tracepoint's fields
bpftrace -l 'tracepoint:syscalls:sys_enter_*'
bpftrace -lv tracepoint:syscalls:sys_enter_openat

# Files opened, with process name
bpftrace -e 'tracepoint:syscalls:sys_enter_openat { printf("%s %s\n", comm, str(args.filename)); }'

# System calls per process
bpftrace -e 'tracepoint:raw_syscalls:sys_enter { @[comm] = count(); }'

# Distribution of read() sizes for one process
bpftrace -e 'tracepoint:syscalls:sys_exit_read /pid == $1/ { @bytes = hist(args.ret); }' 1234

# vfs_read() latency histogram, in microseconds
bpftrace -e 'kprobe:vfs_read { @s[tid] = nsecs; }
  kretprobe:vfs_read /@s[tid]/ { @us = hist((nsecs - @s[tid]) / 1000); delete(@s[tid]); }'

# New processes with arguments
bpftrace -e 'tracepoint:syscalls:sys_enter_execve { join(args.argv); }'
```

::: tip
bpftrace ≥ 0.21 (where `args` became a structure instead of a pointer) accesses tracepoint fields with **`args.field`**; older versions and older documentation use **`args->field`**. Use the form your installed version supports (`bpftrace --version`).
:::

## bpftrace cheat sheet: one-liners (2/2) {.dense .code}

```sh
# On-CPU kernel stacks at 99 Hz
bpftrace -e 'profile:hz:99 { @[kstack] = count(); }'

# User stacks of a process at 49 Hz (needs frame pointers)
bpftrace -e 'profile:hz:49 /pid == $1/ { @[ustack] = count(); }' 1234

# Who blocks? Count off-CPU switches by kernel stack
bpftrace -e 'tracepoint:sched:sched_switch { @[kstack, comm] = count(); }'

# Block I/O size by process
bpftrace -e 'tracepoint:block:block_rq_issue { @[comm] = hist(args.bytes); }'

# Page faults by process
bpftrace -e 'software:page-faults:1 { @[comm] = count(); }'

# TCP retransmits with kernel stack
bpftrace -e 'kprobe:tcp_retransmit_skb { @[kstack] = count(); }'

# Bash commands typed on the system (returned by readline)
bpftrace -e 'uretprobe:/bin/bash:readline { printf("%d %s\n", pid, str(retval)); }'

# Print every 1 s, then clear
bpftrace -e 'tracepoint:raw_syscalls:sys_enter { @n = count(); } interval:s:1 { print(@n); clear(@n); }'
```

## USDT: User Statically Defined Tracing {.dense}

::: columns
::: column
- **Static** probe points placed **by the developer** in the application source, with a **stable name** and **typed arguments**
- Same format as DTrace and SystemTap (`sys/sdt.h`, package `systemtap-sdt-dev` / `systemtap-sdt-devel`)
- At each probe: a single **`nop`** instruction; the location and argument registers are described in the ELF note section **`.note.stapsdt`**
- When a tracer attaches, the kernel turns the `nop` into a breakpoint (a **uprobe**): zero cost when unused, uprobe cost when traced
- **Semaphores** (`.probes` section): a counter the tracer increments, so the application can skip computing expensive arguments when nobody listens
:::
::: column
```c
/* app.c - two USDT probes */
#include <sys/sdt.h>

void handle(const char *path, int status, long us)
{
    DTRACE_PROBE1(myapp, request__start, path);
    /* ... */
    DTRACE_PROBE3(myapp, request__done, path, status, us);
}
```

```sh
gcc -O2 -o app app.c        # no special flag needed
readelf -n app | grep -A4 stapsdt
#   stapsdt  ... NT_STAPSDT (SystemTap probe descriptors)
#     Provider: myapp
#     Name: request__done
#     Arguments: 8@%rbx -4@%ebp 8@%rax
```

`STAP_PROBE*` macros are equivalent; a `.d` file + `dtrace -G -s` generates semaphore-enabled probes.
:::
:::

## USDT: discovering and using probes {.dense .code}

```sh
# 1. Which probes does a binary (or a running process) offer?
readelf -n /usr/lib/postgresql/16/bin/postgres | grep -c stapsdt
tplist -l /usr/bin/python3              # BCC: list USDT probes of a binary
tplist -p "$(pgrep -n node)"            # ... of a running process and its libraries
bpftrace -l 'usdt:/usr/bin/python3:*'   # bpftrace listing
perf buildid-cache --add /usr/bin/python3 && perf list sdt   # perf

# 2. Trace them
trace -p 1234 'u:/usr/bin/python3:function__entry "%s:%s", arg1, arg2'
funccount -p 1234 'u:/usr/lib/x86_64-linux-gnu/libc.so.6:*'
bpftrace -e 'usdt:/usr/bin/python3:python:function__entry
  { @[str(arg1), str(arg2)] = count(); }' -p 1234
```

::: warn
Many distribution binaries are built **without** their optional USDT probes (Python `--with-dtrace`, PostgreSQL `--enable-dtrace`, Ruby `--enable-dtrace`). glibc, OpenJDK (HotSpot), and libraries such as libvirt, QEMU and some database engines usually **do** ship them.
:::

## USDT in common software {.xdense .tight}

| Software | Enable | Notable probes |
|---|---|---|
| **glibc** | always on (`libc.so.6`) | `memory_*` (malloc arenas, `memory_sbrk_more`), `setjmp`, `longjmp`, `lll_lock_wait` (libpthread) |
| **OpenJDK HotSpot** | built in; `-XX:+ExtendedDTraceProbes` for method/object probes | `hotspot:gc__begin`, `gc__end`, `class__loaded`, `thread__start`, `method__entry` |
| **Python (CPython)** | `./configure --with-dtrace` | `python:function__entry`, `function__return`, `gc__start`, `gc__done`, `import__find__load__start` |
| **Node.js** | old versions: `./configure --with-dtrace`; **removed in 2022** (DTrace/SystemTap support dropped, semver-major) | `node:http__server__request`, `http__client__request`, `gc__start`, `gc__done` |
| **Ruby** | `./configure --enable-dtrace` | `ruby:method__entry`, `object__create`, `gc__mark__begin` |
| **PostgreSQL** | `./configure --enable-dtrace` | `postgresql:query__start`, `query__done`, `transaction__commit`, `lock__wait__start`, `checkpoint__start` |
| **MySQL** | **removed in 8.0** (deprecated in 5.7) | use uprobes on `dispatch_command` or the Performance Schema |
| **QEMU, libvirt** | built with SystemTap/dtrace trace backend | QEMU trace events as USDT |

```sh
# PostgreSQL query latency (server built with --enable-dtrace)
bpftrace -e 'usdt:/usr/lib/postgresql/16/bin/postgres:query__start { @s[tid] = nsecs; }
  usdt:/usr/lib/postgresql/16/bin/postgres:query__done /@s[tid]/
  { @us = hist((nsecs - @s[tid]) / 1000); delete(@s[tid]); }'
```

## uprobes on compiled languages: Go {.dense}

::: columns
::: column
- Go binaries keep their symbols (unless built with `-ldflags="-s -w"`): `uprobe:./server:"main.handler"` works
- Since Go 1.17 (amd64) the **register ABI** passes arguments in `RAX, RBX, RCX, RDI, RSI, R8–R11`, not the C order: libbpf `PT_REGS_PARM*` and bpftrace `argN` give **wrong values**. Read registers directly (`reg("ax")` in bpftrace)
- Goroutines move between OS threads: key maps by **goroutine** (from `runtime.g`), not by `tid`
:::
::: column
::: warn
**Never use `uretprobe` on Go functions.** A uretprobe replaces the return address on the stack; when the goroutine stack **grows**, the Go runtime copies it and finds a foreign return address → `fatal error` / crash.
:::

Workaround used by OBI/Beyla and the OTel Go agent: disassemble the function and attach a **uprobe on each `RET` instruction**.

```sh
# Offsets of RET instructions in main.handler
objdump -d --no-show-raw-insn ./server \
  | awk '/<main.handler>:/,/^$/' | grep -w ret
```
:::
:::

## Symbols for JIT runtimes: Java, Node.js, Python {.dense .tight}

JIT-compiled code lives in anonymous memory: profilers see raw addresses (`[unknown]`) unless the runtime publishes a **perf map** `/tmp/perf-<PID>.map` (`start size symbol` per line), read by perf, BCC, bpftrace and most profilers.

| Runtime | Symbols | Stacks |
|---|---|---|
| **Java (HotSpot)** | `jcmd <pid> Compiler.perfmap` (JDK 17+), `-XX:+UnlockDiagnosticVMOptions -XX:+DumpPerfMapAtExit`, or **perf-map-agent** (JVMTI agent, older JDKs) | `-XX:+PreserveFramePointer` (JDK 8u60+), or async-profiler |
| **Node.js (V8)** | `node --perf-basic-prof` (or `--perf-basic-prof-only-functions`) | `--interpreted-frames-native-stack` to see JS functions in the interpreter |
| **Python (CPython 3.12+)** | `python -X perf` or `PYTHONPERFSUPPORT=1`: perf trampolines expose Python function names | needs frame pointers in the interpreter build |
| **.NET** | `DOTNET_PerfMapEnabled=1` | — |

::: tip
Profilers with **built-in interpreter unwinders** (OpenTelemetry eBPF profiler, Parca, py-spy for Python) read runtime structures directly and do not need perf maps.
:::

## perf and BPF {.dense .code}

`perf` (in the kernel tree, `tools/perf`) itself uses BPF for several features, and knows how to symbolize BPF programs:

```sh
# Count cycles and instructions consumed by a loaded BPF program (by prog ID)
perf stat -b 42 -e cycles,instructions -- sleep 10
# Aggregate counter readings in BPF (cheaper with many cgroups)
perf stat --bpf-counters --for-each-cgroup web,db -e cycles -a -- sleep 5
# Off-CPU profiling: on-CPU samples plus BPF-collected blocked time (perf 5.19+)
perf record --off-cpu -g -p 1234 -- sleep 10
# Kernel lock contention, aggregated in BPF (no huge perf.data)
perf lock contention -b -a -- sleep 5
# strace-like tracing; recent perf uses a BPF skeleton to read syscall pointer arguments
perf trace -p 1234
# BPF programs appear in profiles as bpf_prog_<tag>_<name>
perf top
```

::: tip
`perf` needs kernel and user symbols; for BPF programs it relies on `bpf_prog_info` and BTF to annotate JITed code (`perf annotate` can show BPF source lines when the program was built with `-g`).
:::

## Continuous profiling with eBPF {.dense}

::: columns
::: column
### Principle

- A `perf_event` sampling timer (often **19–100 Hz** per CPU) triggers a BPF program
- The program **unwinds the stack in the kernel**, records (stack ID, PID, count) in maps
- An agent reads maps every few seconds, **symbolizes** (often off-host, using build IDs and debuginfod) and ships profiles (pprof, OTLP profiles)
- Whole fleet, all processes, always on, ~1 % CPU or less

### Unwinding without frame pointers

- **.eh_frame / DWARF** unwind tables, converted by the agent into compact tables loaded in BPF maps
- Interpreter-aware unwinders: Python, Ruby, PHP, Perl, JVM, V8, .NET
:::
::: column
### Why it matters

- Compare **before/after a deployment**, across versions or hosts
- Diff flame graphs and find regressions
- Feed cost-reduction work: CPU is money

### Standards

- **pprof** (Google) format: Parca, Pyroscope, Go tooling
- **OpenTelemetry Profiles** signal (OTLP, in development), emitted by the OTel eBPF profiler

```sh
# Requirements, common to these agents
ls /sys/kernel/btf/vmlinux     # BTF
uname -r                       # recent LTS kernel (5.10+ typical)
# privileges: root or CAP_BPF + CAP_PERFMON + CAP_SYS_PTRACE
```
:::
:::

## Parca {.dense}

::: columns
::: column
- Open source continuous profiling, created by **Polar Signals** (which also sells a hosted version, Polar Signals Cloud)
- **parca-agent**: eBPF agent on each node, samples every process at **19 Hz** per CPU, unwinds with DWARF tables in BPF maps
- **parca** server: storage, query (pprof-compatible), flame graphs / icicle graphs, diff
- Discovers Kubernetes pods/containers and labels profiles with their metadata
- Upstream: <https://www.parca.dev>, <https://github.com/parca-dev/parca-agent>
- License: Apache-2.0 (user space); BPF programs GPL
- Status: production-used; recent agent versions build on the **OpenTelemetry eBPF profiler** code
:::
::: column
```sh
# Local test: server + agent (binaries from GitHub releases)
./parca --config-path=parca.yaml            # UI on :7070
sudo ./parca-agent --node=$(hostname) \
     --remote-store-address=localhost:7070 \
     --remote-store-insecure

# Kubernetes
kubectl create namespace parca
kubectl apply -f https://github.com/parca-dev/parca/releases/latest/download/kubernetes-manifest.yaml
kubectl apply -f https://github.com/parca-dev/parca-agent/releases/latest/download/kubernetes-manifest.yaml
```

::: tip
Check the flags of your version with `parca-agent --help`: they evolve quickly between releases.
:::
:::
:::

## Grafana Pyroscope (eBPF mode) {.dense}

::: columns
::: column
- Continuous profiling database by **Grafana Labs** (Pyroscope was acquired in 2023 and merged with Grafana Phlare)
- Two ways to collect: **SDKs** in the application (Go, Java, Python, Ruby, .NET, Rust...) or **eBPF**, with no code change
- eBPF collection runs in **Grafana Alloy** (the Grafana agent), component `pyroscope.ebpf`, discovering targets with `discovery.kubernetes` / `discovery.process`
- Grafana UI: flame graphs, diff, "explore profiles", links from traces to profiles
- Upstream: <https://github.com/grafana/pyroscope>, <https://grafana.com/docs/pyroscope/>
- License: **AGPL-3.0** (server); Alloy: Apache-2.0
:::
::: column
```text
// Grafana Alloy configuration syntax
discovery.kubernetes "pods" {
  role = "pod"
}

pyroscope.ebpf "default" {
  targets    = discovery.kubernetes.pods.targets
  forward_to = [pyroscope.write.backend.receiver]
}

pyroscope.write "backend" {
  endpoint {
    url = "http://pyroscope:4040"
  }
}
```

eBPF mode covers native code (C/C++/Go/Rust) and Python directly; for Java, Ruby or .NET, the SDKs give better symbols.
:::
:::

## OpenTelemetry eBPF profiler {.dense}

::: columns
::: column
- Whole-system profiler **donated by Elastic** to OpenTelemetry in 2024 (formerly the Elastic Universal Profiling agent, itself from the optimyze.cloud acquisition)
- Upstream: <https://github.com/open-telemetry/opentelemetry-ebpf-profiler>
- License: Apache-2.0 (BPF code also under GPL)
- **No frame pointers and no debug symbols needed on the host**: native unwinding from `.eh_frame`, plus in-kernel unwinders for **HotSpot JVM, V8 (Node.js), CPython, Ruby, PHP, Perl, .NET, Go**
- Mixed stacks: kernel → native → interpreted frames in one trace
- Emits **OTLP profiles**; also used inside the OpenTelemetry Collector (as a receiver), by Elastic, Grafana Pyroscope, Parca and others
:::
::: column
### Requirements and status

- x86-64 and arm64
- Minimum kernel raised over time to match distributions still supported (5.10+ for current releases; see the README for the exact floor)
- Status: OpenTelemetry project, the OTLP **profiles** signal is still experimental: expect format changes

### Why it is a reference

- Its unwinders and symbolization pipeline are reused by many vendors: improvements land once, in the open
- Low overhead by design: unwinding tables are built per executable, once, and shared across processes
:::
:::

## Continuous profilers compared {.dense .tight}

| | Parca | Grafana Pyroscope (eBPF) | OTel eBPF profiler | Polar Signals Cloud |
|---|---|---|---|---|
| Model | Self-hosted server + agent | Self-hosted or Grafana Cloud | Agent / Collector receiver, any OTLP back end | SaaS (Parca-based) |
| Collector | parca-agent | Grafana Alloy `pyroscope.ebpf` | the profiler itself | parca-agent |
| Interpreted languages (no SDK) | Python, Ruby, JVM and more (OTel unwinders) | Python; SDKs for others | JVM, V8, CPython, Ruby, PHP, Perl, .NET, Go | same as Parca |
| Storage / query | FrostDB (Apache Arrow), pprof API | Pyroscope DB, Grafana | depends on back end | managed |
| License | Apache-2.0 | AGPL-3.0 | Apache-2.0 | commercial |

::: tip
All three open source options converge on the **same unwinding code** (OTel eBPF profiler): the real choice is the **back end and UI** you already use (Grafana stack, OTLP pipeline, or a dedicated profiler).
:::

## Auto-instrumentation: how eBPF APM works {.dense}

::: columns
::: column
### Data sources

- **kprobes / tracepoints on sockets** (`tcp_sendmsg`, `tcp_recvmsg`, `sys_enter_read/write`): bytes, latency, connection 4-tuple, PID, container
- **uprobes on TLS libraries** (`SSL_read`, `SSL_write` in OpenSSL/BoringSSL; Go `crypto/tls`): see plaintext before encryption
- **uprobes on language functions** (Go `net/http`, gRPC, `database/sql`): request boundaries
- In-kernel or user-space **protocol parsers**: HTTP/1.x, HTTP/2, gRPC, SQL (MySQL, PostgreSQL), Redis, Kafka, DNS...
:::
::: column
### Output

- **RED metrics** per service and endpoint (Prometheus / OTLP)
- **Spans** with timing, status, route
- **Service map** from observed connections

### Limits

- **Context propagation** across services needs the trace header: some tools inject `traceparent` (Go uprobes, or via a tc/sk_msg program), others only correlate within a process
- Statically linked or custom TLS, QUIC/HTTP/3 and encrypted payloads in kernel TLS can be blind spots
- Business attributes (user ID, order) are invisible: SDKs remain useful
:::
:::

## OpenTelemetry eBPF Instrumentation (OBI) and Grafana Beyla {.xdense}

::: columns
::: column
- **Beyla** started at Grafana Labs (2023); **donated to OpenTelemetry in May 2025** and renamed **OpenTelemetry eBPF Instrumentation (OBI)**
- Beyla continues as **Grafana's distribution of OBI** (Beyla 2.5+ vendors the OBI code and adds Grafana-specific features)
- Zero-code **RED metrics and traces** (HTTP/S, gRPC, SQL, Redis, Kafka...) for Go, Java, .NET, Node.js, Python, Ruby, Rust, C/C++
- Go: function uprobes with **context propagation**; others: socket and TLS probes
- Exports **OTLP** and Prometheus, with Kubernetes metadata
- Upstream: <https://github.com/open-telemetry/opentelemetry-ebpf-instrumentation>, <https://github.com/grafana/beyla>
- License: Apache-2.0
:::
::: column
### Requirements

- Linux with **BTF**, kernel 5.8+ (RHEL 4.18 kernels with backports are supported); x86-64 or arm64
- Root, or capabilities such as `CAP_BPF`, `CAP_PERFMON`, `CAP_SYS_PTRACE`, `CAP_NET_RAW`, `CAP_DAC_READ_SEARCH`, `CAP_CHECKPOINT_RESTORE`

```sh
# Instrument the process listening on port 8080
docker run --rm --privileged --pid=host \
  -e BEYLA_OPEN_PORT=8080 \
  -e OTEL_EXPORTER_OTLP_ENDPOINT=http://collector:4318 \
  grafana/beyla:latest
```

OBI uses the **`OTEL_EBPF_`** prefix for the same settings (`OTEL_EBPF_OPEN_PORT`).
:::
:::

## OpenTelemetry Go auto-instrumentation and Odigos {.xdense}

::: columns
::: column
### OTel Go auto-instrumentation

- <https://github.com/open-telemetry/opentelemetry-go-instrumentation>, Apache-2.0, status **beta**
- Attaches **uprobes** to known functions of Go libraries: `net/http` (client and server), gRPC, `database/sql`, `segmentio/kafka-go`, and the OTel Go API itself (to bridge manual spans)
- Reads struct offsets per library version from a generated **offsets table**; writes the `traceparent` header into outgoing requests from BPF (needs `bpf_probe_write_user`, so kernel lockdown must be off)
- Runs as a sidecar or a separate process sharing the PID namespace

```sh
OTEL_GO_AUTO_TARGET_EXE=/app/server \
OTEL_SERVICE_NAME=api otel-go-instrumentation
```
:::
::: column
### Odigos

- <https://github.com/odigos-io/odigos>, Apache-2.0 (open core, enterprise edition)
- **Kubernetes operator**: discovers workloads, picks an instrumentation per language (eBPF for Go, OTel SDK agents for Java/Python/Node.js/.NET), deploys **OpenTelemetry Collectors**, routes data to 50+ back ends
- Installed with the `odigos` CLI or Helm; configuration through a UI or CRDs

```sh
odigos install
odigos ui        # select namespaces/workloads and destinations
```
:::
:::

## Pixie {.dense}

::: columns
::: column
- Kubernetes-native observability platform, created by Pixie Labs, acquired by **New Relic** and **contributed to the CNCF** (sandbox)
- Upstream: <https://px.dev>, <https://github.com/pixie-io/pixie>, license Apache-2.0
- **Vizier** agents (PEMs) on each node trace with eBPF and keep data **in the cluster** (in-memory, short retention, a few hours)
- Automatic protocol tracing: HTTP/1, HTTP/2/gRPC, DNS, MySQL, PostgreSQL, Cassandra, Redis, Kafka, NATS, AMQP, Mongo; TLS through OpenSSL/Go uprobes
- Continuous CPU profiling, network flows, resource metrics
- Queries in **PxL**, a Pandas-like Python dialect; scripts in a UI, CLI or API
:::
::: column
```sh
# CLI and deployment (needs a Pixie Cloud: hosted or self-hosted)
bash -c "$(curl -fsSL https://withpixie.ai/install.sh)"   # read before running
px deploy
px run px/http_data          # recent HTTP requests
px run px/service_stats      # RED metrics per service
px live px/cluster           # live terminal view
```

::: warn
Pixie keeps request **bodies and headers** (possibly personal data) in cluster memory: review Pixie's data redaction options before production use. Kernel ≥ 4.14; check node memory use (Vizier reserves a configurable memory budget).
:::
:::
:::

## More open source APM built on eBPF {.dense .tight}

| Project | What it is | eBPF role | License / status |
|---|---|---|---|
| **Coroot** <https://coroot.com>, `coroot-node-agent` | Observability platform with automatic **service map**, SLOs, root-cause hints, cost monitoring | Node agent: TCP connections, latency, retransmits, L7 protocols, eBPF profiler; stores in Prometheus + ClickHouse | Apache-2.0 (community), enterprise edition |
| **DeepFlow** <https://deepflow.io> | **Zero-code distributed tracing** and full-stack metrics, from Yunshan Networks | Agent (Rust) traces syscalls and sockets, correlates spans across threads and hosts without headers; also cBPF/AF_PACKET for network | Apache-2.0 |
| **Kyanos** (see section XVI) | CLI to analyze request latency and kernel time | Socket/NIC hooks, per-request timing through the stack | Apache-2.0 |
| **Caretta** (groundcover) <https://github.com/groundcover-com/caretta> | Instant Kubernetes **service map** in Grafana | Tracks TCP connections and bytes; exports Prometheus metrics | Apache-2.0, low activity: check before adopting |
| **groundcover**, **Datadog USM**, **New Relic eAPM**, **Dynatrace**, **Splunk (OBI)** | Commercial APM agents | eBPF collection for metrics/traces/network | Proprietary |

::: tip
Evaluation checklist: supported **protocols** and TLS libraries, kernel floor, **privileges** (privileged DaemonSet?), memory per node, PII handling, export format (**OTLP** keeps you vendor-neutral).
:::

## Metrics exporters {.xdense}

::: columns
::: column
### Cloudflare `ebpf_exporter`

- <https://github.com/cloudflare/ebpf_exporter>, MIT
- Turns **your own** libbpf CO-RE programs into **Prometheus metrics**: counters and histograms in BPF maps + a YAML file describing labels and decoders (ksym, cgroup, inet_ip...)
- Ships examples: block I/O latency, run-queue latency, page cache, TCP retransmits, shrinker latency, OOM kills, cgroup-aware metrics
- Supports **OpenTelemetry tracing** of kernel events (spans from BPF)

```sh
ebpf_exporter --config.dir=examples \
              --config.names=biolatency,timers
curl -s localhost:9435/metrics | grep ebpf_exporter_bio
```
:::
::: column
### Netdata eBPF plugin

- <https://github.com/netdata/netdata> (`ebpf.plugin`), GPL-3.0+
- Per-application and per-cgroup charts: process lifecycle, file I/O, VFS, sockets, swap, page cache, OOM, hard/soft IRQs, `sync` calls, mount, SHM
- Ships CO-RE and legacy programs; enabled in `ebpf.d.conf`

### Kepler (energy)

- <https://github.com/sustainable-computing-io/kepler>, Apache-2.0, CNCF sandbox
- Estimates **power per pod/container** from RAPL and other power sources
- Early versions used eBPF for per-process CPU utilization; the **0.10 rewrite (2025) dropped eBPF** for that and reads procfs/cgroup statistics: a sign that eBPF is not always the right tool
:::
:::

## Inspektor Gadget {.dense}

::: columns
::: column
- <https://inspektor-gadget.io>, <https://github.com/inspektor-gadget/inspektor-gadget>, Apache-2.0 (BPF programs GPL-2.0), **CNCF sandbox**
- A framework and a collection of **gadgets**: eBPF tools packaged as **OCI images** (`ghcr.io/inspektor-gadget/gadget/<name>`), enriched with **Kubernetes and container metadata** (namespace, pod, container)
- Runs on Kubernetes (`kubectl gadget`), on a single host or Docker host (`ig`), or embedded as a Go library
- Write your own gadgets: `*.bpf.c` + metadata, built with `ig image build`
- Signed gadget images and allowed-gadget lists for security
:::
::: column
```sh
# Single host: trace exec in all containers
sudo ig run trace_exec:latest
sudo ig run trace_open:latest -c mycontainer

# Kubernetes
kubectl krew install gadget          # or the release binary
kubectl gadget deploy                # DaemonSet in gadget namespace
kubectl gadget run trace_tcp:latest -n shop
kubectl gadget run top_file:latest --podname web-0
kubectl gadget run snapshot_process:latest -A
kubectl gadget undeploy
```

Gadget families: `trace_*` (exec, open, tcp, dns, signal, oomkill, capabilities...), `top_*` (file, tcp, block I/O), `snapshot_*` (process, socket), `profile_*` (CPU, block I/O), `audit_seccomp`, `advise_seccomp`. Run `ig run --help` or see the gadget catalog for the current list.
:::
:::

## kubectl-trace and debugging nodes {.dense}

::: columns
::: column
### kubectl-trace

- <https://github.com/iovisor/kubectl-trace>, `kubectl` plugin that **schedules bpftrace programs** on a node or a pod as a Kubernetes Job
- **No longer actively maintained**: prefer Inspektor Gadget or a debug pod

```sh
kubectl trace run node/worker-1 \
  -e 'tracepoint:syscalls:sys_enter_openat { @[comm] = count(); }'
kubectl trace run pod/web-0 -a \
  -e 'uprobe:/proc/$container_pid/exe:main.handler { @ = count(); }'
```
:::
::: column
### Without a plugin: a privileged debug pod

```sh
kubectl debug node/worker-1 -it --profile=sysadmin \
  --image=quay.io/iovisor/bpftrace:latest -- bash
# inside: host filesystem in /host
bpftrace -e 'tracepoint:sched:sched_process_exec { printf("%s\n", comm); }'
```

- Needs `/sys/kernel/debug`, `/sys/kernel/tracing`, `/sys/fs/bpf` and kernel headers or BTF from the host
- The `sysadmin` profile gives a **privileged** container: restrict who can use `kubectl debug` on nodes (RBAC)
:::
:::

## Observing BPF programs themselves {.dense .code}

```sh
# 1. Turn on run-time statistics (small overhead: two timestamps per run)
sudo sysctl -w kernel.bpf_stats_enabled=1          # kernel 5.1+
sudo bpftool prog show
#   42: kprobe  name trace_vfs_read  tag 1c2e5b0a...  gpl  run_time_ns 81234567 run_cnt 1203456
#   average cost = run_time_ns / run_cnt  (here ~67 ns per run)
sudo sysctl -w kernel.bpf_stats_enabled=0          # turn off when done

# 2. bpftop (Netflix): top-like view of all BPF programs
sudo bpftop          # https://github.com/Netflix/bpftop  (Apache-2.0, Rust)
#   period average runtime, events/s, estimated CPU % per program; enables stats itself

# 3. Hardware counters of a program (fentry/fexit based, kernel 5.7+, bpftool built with skeletons)
sudo bpftool prog profile id 42 duration 10 cycles instructions llc_misses

# 4. perf sees JITed programs too
sudo perf stat -b 42 -e cycles,instructions -- sleep 10
sudo perf top        # bpf_prog_<tag>_<name> entries
```

::: tip
Also check `bpftool map show` for **map memory** (`memlock`) and `bpftool link show` / `bpftool perf show` for **who attached what** (PIDs holding the program).
:::

## Overhead: what does one event cost? {.dense .tight}

| Event source | Typical cost per event (x86-64, JIT on) | Notes |
|---|---|---|
| Tracepoint, raw tracepoint, `fentry`/`fexit` | **tens of ns** | Preferred for hot paths |
| kprobe / kretprobe | **~100 ns range** (more without ftrace-based optimization) | kretprobe costs more than kprobe |
| uprobe / uretprobe / USDT | **~1 µs or more**: a breakpoint trap into the kernel | Recent kernels optimize some uprobes; still 10× kernel probes |
| Per-event output to user space (perf buffer, ring buffer) | adds hundreds of ns + user-space wake-ups | Aggregate in kernel whenever possible |
| Stack walk (`kstack`, `ustack`, `bpf_get_stackid`) | µs range, depends on depth | Sample instead of tracing every event |

| Event | Rate on a busy server | Consequence |
|---|---|---|
| System calls, VFS reads | 100 k – 10 M /s | Even 100 ns per event = up to 1 CPU |
| Scheduler switches | 10 k – 1 M /s | Prefer histograms (`runqlat`) to per-event output |
| Packets | 1 M – 100 M /s | Use XDP/tc counters, never per-packet printing |
| `execve`, TCP connects, OOM | 1 – 10 k /s | Per-event output is fine |

::: warn
These are **orders of magnitude**, not guarantees: measure with `bpf_stats_enabled` / `bpftop` and with your workload's own metrics before and after.
:::

## Sampling vs. tracing, and losing events {.dense}

::: columns
::: column
### Sampling (profile, `perf_event`)

- Fixed cost (N samples/s per CPU), independent of the workload
- Statistically correct for **where time goes**; misses rare, short events
- Use **99 or 49 Hz** to avoid lock-step with timers (100 Hz)

### Tracing (every event)

- Exact counts and latency distributions, catches outliers
- Cost proportional to event rate: check the rate first (`funccount`, `perf stat -e`)
:::
::: column
### When user space cannot keep up

- **perf buffer**: per-CPU; overflow is reported as `lost N samples` (BCC: `Possibly lost N samples`)
- **ring buffer** (5.8+): shared, ordered; `bpf_ringbuf_reserve()` returns NULL when full → count drops in a map and report them
- Fixes: larger buffer (`-b`, `page_cnt`), filter earlier in BPF, aggregate instead of streaming, faster consumer (C instead of Python)
- **Maps full**: `bpf_map_update_elem()` fails with `-E2BIG`/`-ENOMEM`: size maps for peak cardinality, use LRU hash maps for tracking tables
- **bpftrace**: `Lost N events` warnings; tune `BPFTRACE_PERF_RB_PAGES`, `BPFTRACE_MAP_KEYS_MAX` (or `config` block in recent versions)
:::
:::

## Production checklist for eBPF observability {.dense}

::: columns
::: column
### Before running

- Kernel version, **BTF** present, `CONFIG_BPF_SYSCALL`, `CONFIG_DEBUG_INFO_BTF` (`labs/tools/check-env.sh`)
- Least privilege: `CAP_BPF` + `CAP_PERFMON` (+ `CAP_NET_ADMIN`, `CAP_SYS_PTRACE` when needed) rather than full root
- **Lockdown** (Secure Boot) can block `bpf_probe_read_kernel` / `bpf_probe_write_user` and kprobes on some distributions
- Check the **event rate** before attaching per-event tools to hot paths
- Prefer CO-RE binaries (libbpf-tools) over compiling on the host
:::
::: column
### While running

- Time-box ad hoc tools (`timeout 30 biosnoop`, duration arguments)
- Watch **CPU and memory** of the tool itself (`bpftop`, `top`)
- Watch for **lost events** messages
- Treat output as **sensitive** (paths, command lines, TLS plaintext, SQL)

### After

- Detach everything: no leftover pins in `/sys/fs/bpf`, links (`bpftool link`), kprobe events (`/sys/kernel/tracing/kprobe_events`), tc filters, XDP programs
- Record what was run (change management, audit logs: BPF program loads are visible to auditd and to `bpftool prog`)
:::
:::

## Selection guide (1/2): "I want to know..." {.dense .tight}

| Question | First tool | Then |
|---|---|---|
| What is running, including short-lived processes? | `execsnoop` | `exitsnoop`, `pidpersec` |
| Why is the CPU busy? | `profile -F 99` → flame graph | Parca / Pyroscope for history |
| Why is my process slow but CPU is idle? | `offcputime` → off-CPU flame graph | `wakeuptime`, `offwaketime` |
| Are threads waiting for a CPU? | `runqlat` | `runqlen`, `runqslower`, `cpuunclaimed` |
| Is the disk slow? | `biolatency -D` | `biosnoop -Q`, `biotop`, `bitesize` |
| Is it the file system or the disk? | `ext4dist` / `fsdist` vs `biolatency` | `ext4slower 10`, `cachestat` |
| Which files are used or missing? | `opensnoop -x` | `filetop`, `statsnoop`, `filelife` |
| Is memory leaking? | `memleak -p PID` | `oomkill`, `slabratetop` |
| Is the system reclaiming memory? | `drsnoop` | `vmstat 1`, `cachestat` |

## Selection guide (2/2): "I want to know..." {.dense .tight}

| Question | First tool | Then |
|---|---|---|
| Who connects to whom? | `tcpconnect`, `tcpaccept` | `tcplife`, Coroot / Caretta service map |
| Is the network losing packets? | `tcpretrans`, `tcpdrop` | `tcprtt`, `softirqs`, `netqtop` |
| Is DNS slow? | `gethostlatency` | Inspektor Gadget `trace_dns` in Kubernetes |
| What are my HTTP/gRPC latencies, without code changes? | OBI / Beyla, Pixie | Kyanos (per request, CLI) |
| Which function is slow? | `funclatency` | `funcslower`, `trace`, bpftrace |
| How often is this function called, and from where? | `funccount` | `stackcount -P` |
| What is happening inside Python / Java / Node.js? | `ucalls`, `ugc`, USDT | OTel eBPF profiler (mixed stacks) |
| What happens in my Kubernetes pod? | Inspektor Gadget (`trace_*`, `top_*`) | `kubectl debug node/...` + bpftrace |
| Which BPF program costs the most? | `bpftop` | `bpftool prog profile`, `perf stat -b` |
| Long-term metrics in Prometheus? | `ebpf_exporter` | Netdata eBPF plugin |

## Key references for this section {.dense}

::: columns
::: column
### Books

- Brendan Gregg, *BPF Performance Tools*, Addison-Wesley, 2019 — the catalog behind most tools here
- Brendan Gregg, *Systems Performance*, 2nd ed., Addison-Wesley, 2020 — methodologies (USE, off-CPU analysis)
- Liz Rice, *Learning eBPF*, O'Reilly, 2023

### Repositories

- BCC tools and libbpf-tools: <https://github.com/iovisor/bcc>
- bpftrace: <https://github.com/bpftrace/bpftrace>
- FlameGraph: <https://github.com/brendangregg/FlameGraph>
:::
::: column
### Documentation

- BCC tutorial and reference guide: `docs/tutorial.md`, `docs/reference_guide.md` in the BCC repository
- bpftrace manual: <https://bpftrace.org/docs>
- Kernel USDT/uprobe docs: <https://docs.kernel.org/trace/uprobetracer.html>
- Gregg's eBPF page: <https://www.brendangregg.com/ebpf.html>

### Projects

- Parca, Pyroscope, OpenTelemetry eBPF profiler, OBI/Beyla, Pixie, Coroot, DeepFlow, Inspektor Gadget, ebpf_exporter, bpftop — URLs on their slides and in "Further Reading"
:::
:::

# XXI. Security: Runtime Protection and Hardening

## eBPF and security: two sides of the same coin {.dense}

::: columns
::: column
### eBPF **for** security

- **See everything**: process, file, network and kernel events, with container and Kubernetes context, at low overhead
- **Decide in the kernel**: filter events before they reach user space, or **deny** an operation synchronously (BPF LSM, cgroup hooks, `bpf_send_signal()`)
- **Ship policies without kernel modules**: CO-RE programs run on many kernels without a rebuild
- Used by Falco, Tetragon, Tracee, KubeArmor, Pulsar, Sysmon for Linux, systemd, Cilium...
:::
::: column
### Security **of** eBPF

- A loaded program runs **in the kernel**, with access to kernel memory through helpers
- Loading needs privileges (`CAP_BPF` + `CAP_PERFMON` / `CAP_NET_ADMIN`, or `CAP_SYS_ADMIN`): **whoever can load BPF is close to root**
- The **verifier** is the main safety boundary: its bugs are kernel bugs
- The same capabilities that power defense tools can be **abused** by an attacker who is already privileged
:::
:::

::: tip
This section is defensive: how to use eBPF to protect a system, and how to protect a system **against** misuse of eBPF.
:::

## The eBPF security landscape {.image}

![](diagrams/i-security-landscape.svg)

## Detect or enforce? Where is the decision taken? {.dense .tight}

| Approach | Decision taken in | Latency | Can it block? | Examples |
|---|---|---|---|---|
| **Observe, decide in user space** | User-space agent evaluates rules on a stream of events | ms (asynchronous) | No — alert only, or kill **after** the fact | Falco, Tracee, Sysmon for Linux, Pulsar |
| **Filter in kernel, decide in user space** | BPF program drops uninteresting events; agent decides on the rest | lower volume | No | Tetragon (observability mode), Tracee scopes |
| **Decide in the kernel, synchronously** | BPF program attached to an LSM hook returns an error | µs, inline | **Yes** — the operation fails with `-EPERM` | BPF LSM, KubeArmor (BPF LSM), systemd `RestrictFileSystems=` |
| **Kill or override in the kernel** | BPF program on a kprobe sends a signal or overrides a return value | µs, inline | **Yes** — process killed or call fails | Tetragon `Sigkill`, `Override` |
| **cgroup BPF** | Program attached to a cgroup hook (socket, device, sysctl) | µs, inline | **Yes** | systemd `IPAddressDeny=`, `DevicePolicy=` |

::: warn
Asynchronous detection has a **race window**: by the time user space reads the event, the file may already be read or the connection open. Use in-kernel enforcement for anything that must not happen.
:::


## BPF LSM (KRSI): overview {.dense}

- **BPF LSM**, first presented as **KRSI** (Kernel Runtime Security Instrumentation, Google), merged in **Linux 5.7** (2020)
- Lets privileged users attach eBPF programs to **LSM hooks** (`security_*()` functions, ~250 of them) — the same hooks SELinux, AppArmor and Landlock use
- A program can **audit** (log and allow) or **enforce** (return a negative errno to deny)
- Requirements:
  - `CONFIG_BPF_LSM=y` and `CONFIG_DEBUG_INFO_BTF=y`
  - `bpf` in the list of **active** LSMs: `CONFIG_LSM` at build time, or the `lsm=` kernel parameter at boot
  - Program type `BPF_PROG_TYPE_LSM`, attach type `BPF_LSM_MAC` (global) or `BPF_LSM_CGROUP` (per cgroup, **Linux 6.0**)
- **Stacking**: BPF LSM runs **in addition** to the other LSMs, in the order of the `lsm=` list. Each hook stops at the **first denial**: BPF can add restrictions, never **grant** what another LSM denied

```sh
grep BPF_LSM /boot/config-$(uname -r)       # CONFIG_BPF_LSM=y
cat /sys/kernel/security/lsm                 # must contain "bpf"
# otherwise, keep the current list and append bpf on the kernel command line:
#   lsm=lockdown,capability,landlock,yama,apparmor,bpf
```

## BPF LSM: how a decision is made {.image}

![](diagrams/i-bpf-lsm-flow.svg)

## BPF LSM: program anatomy {.xcode .dense}

```c
// Deny execution of binaries that live on one file system (e.g. a tmpfs /tmp).
#include "vmlinux.h"
#include <bpf/bpf_helpers.h>
#include <bpf/bpf_tracing.h>
#include <bpf/bpf_core_read.h>

#define EPERM 1
const volatile __u32 blocked_dev;            /* st_dev of the file system, set by the loader */

SEC("lsm/bprm_check_security")
int BPF_PROG(deny_exec_from_dev, struct linux_binprm *bprm, int ret)
{
    if (ret != 0)                             /* an earlier BPF LSM program already denied */
        return ret;
    __u32 dev = BPF_CORE_READ(bprm, file, f_inode, i_sb, s_dev);
    if (dev == blocked_dev) {
        bpf_printk("exec denied on dev %u", dev);
        return -EPERM;                        /* execve() fails with EPERM */
    }
    return 0;                                 /* allow */
}

char LICENSE[] SEC("license") = "GPL";      /* BPF LSM requires a GPL-compatible license */
```

- Arguments are the hook arguments (`include/linux/lsm_hook_defs.h`), plus a last `int ret`: the return value of the **previous BPF program** on the same hook
- Load and attach with a libbpf skeleton (`*_bpf__attach()`), or `bpftool prog load … autoattach`

## BPF LSM: loading, testing and operating a policy {.xcode .dense}

```c
/* loader: deny_exec.c (libbpf skeleton generated from deny_exec.bpf.c) */
struct stat st;
if (stat("/tmp", &st)) { perror("stat"); return 1; }

struct deny_exec_bpf *skel = deny_exec_bpf__open();
skel->rodata->blocked_dev = st.st_dev;          /* kernel encoding of dev_t, see note */
if (deny_exec_bpf__load(skel) || deny_exec_bpf__attach(skel))
        goto fail;
/* keep the policy after the loader exits */
bpf_link__pin(skel->links.deny_exec_from_dev, "/sys/fs/bpf/deny_exec");
```

```sh
sudo ./deny_exec                          # load, attach, pin
cp /bin/true /tmp/t && /tmp/t             # -> "Operation not permitted"
sudo bpftool link show                    # type lsm, attach_btf_id = bprm_check_security
sudo rm /sys/fs/bpf/deny_exec             # unpin = detach (once no fd holds the link)
```

- `st_dev` (user space, `new_encode_dev()`) and `s_dev` (kernel, `MKDEV`) use **different encodings**: convert with `major()`/`minor()` and rebuild the kernel value (`major << 20 | minor`) in the loader
- Test policies in a **VM**: a wrong `bprm_check_security` policy can make the system unbootable
- Prefer **audit first**: log with a ring buffer, then switch the return value to `-EPERM`

## BPF LSM: return values and program flavors {.dense .tight}

| Section name | Attach type | Behavior |
|---|---|---|
| `SEC("lsm/<hook>")` | `BPF_LSM_MAC` | Global; return **0** to allow, **negative errno** to deny. For `void` hooks the return value is ignored |
| `SEC("lsm.s/<hook>")` | `BPF_LSM_MAC`, **sleepable** | Can call helpers that may sleep: `bpf_ima_inode_hash()`, `bpf_ima_file_hash()`, `bpf_copy_from_user()`, `bpf_d_path()`... (sleepable LSM programs since **5.11**) |
| `SEC("lsm_cgroup/<hook>")` | `BPF_LSM_CGROUP` | Per cgroup (**6.0**), attached with `bpf_program__attach_cgroup()`. Return **1 to allow, 0 to deny** (`-EPERM`) — note the different convention |

- Not every hook is available: hooks that cannot safely be overridden are on a deny list in `kernel/bpf/bpf_lsm.c` (`bpf_lsm_disabled_hooks`)
- Useful helpers: `bpf_get_current_task_btf()`, `bpf_get_current_cgroup_id()`, `bpf_d_path()` (allow-listed hooks), `bpf_ima_*` (IMA measurements), `bpf_get_current_comm()`
- Pin the **link** (`bpftool link pin`) to keep the policy after the loader exits; a policy that disappears when a daemon crashes **fails open**

## BPF LSM: hooks worth knowing {.dense .tight}

| Hook | Called when | Typical policy |
|---|---|---|
| `bprm_check_security`, `bprm_creds_for_exec` | `execve()` | Allow-list binaries, deny exec from writable mounts |
| `file_open`, `file_permission` | Open, then each read/write | Protect secrets (`/etc/shadow`, keys), integrity monitoring |
| `inode_unlink`, `inode_rename`, `path_unlink`¹ | File deletion and renaming | Protect logs and audit trails |
| `mmap_file`, `file_mprotect` | Memory mapping, `mprotect()` | Deny W+X memory, block code injection |
| `socket_create`, `socket_connect`, `socket_bind` | Socket operations | Egress control per process or cgroup |
| `task_kill`, `ptrace_access_check` | Signals, debugging | Protect an agent from being killed or traced |
| `kernel_module_request`, `kernel_read_file`, `kernel_load_data` | Module and firmware loading | Block module loading after boot |
| `bpf`, `bpf_prog`, `bpf_map` | `bpf()` syscall, program and map access | **Restrict who can load BPF** |
| `sb_mount`, `move_mount` | Mounting | Deny mounts from containers |

¹ `path_*` hooks need `CONFIG_SECURITY_PATH`. Hook signatures change between kernel versions: check `include/linux/lsm_hook_defs.h` for your kernel, and use CO-RE.

## seccomp-bpf: filtering system calls with classic BPF {.xdense .tight}

- **seccomp** (2.6.12) restricts the system calls a process can make; **seccomp-bpf** (**3.5**) uses a **classic BPF** (cBPF) program as the filter — not eBPF
- The filter sees only `struct seccomp_data`: syscall number, architecture, instruction pointer and the **six raw arguments**. It **cannot dereference pointers** (no path names, no socket addresses)
- Installed with `prctl(PR_SET_NO_NEW_PRIVS, 1)` + `seccomp(SECCOMP_SET_MODE_FILTER, …)`; inherited across `fork()` and `execve()`, **can never be removed**
- Return actions, by precedence:

| Action | Effect |
|---|---|
| `SECCOMP_RET_KILL_PROCESS` (4.14) / `KILL_THREAD` | Kill the process / thread |
| `SECCOMP_RET_TRAP` | Send `SIGSYS` |
| `SECCOMP_RET_ERRNO` | Fail the call with an errno |
| `SECCOMP_RET_USER_NOTIF` (5.0) | Ask a **supervisor** process through a notification fd (container runtimes, `seccomp notify`) |
| `SECCOMP_RET_TRACE` | Notify a ptrace tracer |
| `SECCOMP_RET_LOG` (4.14) / `ALLOW` | Log and allow / allow |

- Write filters with **libseccomp** (`seccomp_rule_add()`), or use profiles: Docker/containerd `RuntimeDefault`, systemd `SystemCallFilter=`

## seccomp in practice: libseccomp and systemd {.code}

```c
/* gcc sandbox.c -lseccomp */
#include <seccomp.h>
#include <errno.h>

int lock_down(void)
{
    scmp_filter_ctx ctx = seccomp_init(SCMP_ACT_ALLOW);          /* default action */
    if (!ctx) return -1;
    seccomp_rule_add(ctx, SCMP_ACT_ERRNO(EPERM), SCMP_SYS(bpf), 0);
    seccomp_rule_add(ctx, SCMP_ACT_ERRNO(EPERM), SCMP_SYS(perf_event_open), 0);
    seccomp_rule_add(ctx, SCMP_ACT_KILL_PROCESS, SCMP_SYS(ptrace), 0);
    int rc = seccomp_load(ctx);                 /* sets no_new_privs by default */
    seccomp_release(ctx);
    return rc;
}
```

```ini
# systemd unit: same idea, with predefined syscall groups
[Service]
SystemCallFilter=@system-service
SystemCallFilter=~@privileged @debug bpf
SystemCallErrorNumber=EPERM
```

```sh
grep Seccomp /proc/<pid>/status          # 0 = disabled, 1 = strict, 2 = filter
systemd-analyze syscall-filter @privileged
```

## Landlock: unprivileged self-sandboxing {.xcode .dense}

```c
#include <linux/landlock.h>
#include <sys/syscall.h>
#include <sys/prctl.h>
#include <fcntl.h>
#include <unistd.h>

struct landlock_ruleset_attr ra = {
    .handled_access_fs = LANDLOCK_ACCESS_FS_READ_FILE | LANDLOCK_ACCESS_FS_WRITE_FILE |
                         LANDLOCK_ACCESS_FS_EXECUTE   | LANDLOCK_ACCESS_FS_READ_DIR,
};
int rfd = syscall(SYS_landlock_create_ruleset, &ra, sizeof(ra), 0);

struct landlock_path_beneath_attr pb = {                 /* allow read + exec under /usr */
    .allowed_access = LANDLOCK_ACCESS_FS_READ_FILE | LANDLOCK_ACCESS_FS_EXECUTE |
                      LANDLOCK_ACCESS_FS_READ_DIR,
    .parent_fd = open("/usr", O_PATH | O_CLOEXEC),
};
syscall(SYS_landlock_add_rule, rfd, LANDLOCK_RULE_PATH_BENEATH, &pb, 0);

prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0);
syscall(SYS_landlock_restrict_self, rfd, 0);              /* from now on: only /usr is readable */
```

- Query the supported **ABI** first: `syscall(SYS_landlock_create_ruleset, NULL, 0, LANDLOCK_CREATE_RULESET_VERSION)` — ABI 1 (5.13), 2 (5.19, refer), 3 (6.2, truncate), 4 (6.7, TCP), 5 (6.10, ioctl on devices), 6 (6.12, scoping)
- Not eBPF, but the natural **unprivileged** complement to BPF LSM; Rust and Go libraries exist (`landlock` crate, `go-landlock`)

## seccomp, Landlock or BPF LSM? {.xdense .tight}

| | **seccomp-bpf** | **Landlock** | **BPF LSM** |
|---|---|---|---|
| Since | 3.5 (2012) | 5.13 (2021) | 5.7 (2020) |
| Program language | Classic BPF filter | No program: a ruleset built with 3 syscalls | eBPF (C + libbpf) |
| Who can use it | **Any process**, on itself (with `no_new_privs`) | **Any process**, on itself — designed for unprivileged sandboxing | **Privileged** only (`CAP_BPF` + `CAP_PERFMON`, or `CAP_SYS_ADMIN`) |
| Scope | The process and its children | The process and its children | **Whole system**, or one cgroup (`lsm_cgroup`) |
| What it sees | Syscall number and raw arguments | File system access rights; TCP bind/connect ports (ABI 4, 6.7); scoping of abstract UNIX sockets and signals (ABI 6, 6.12) | Full kernel objects at each LSM hook: inodes, paths, credentials, sockets, cgroups |
| Typical use | Shrink the kernel attack surface of a service or container | Self-sandboxing applications (sandbox their own file access) | Host-wide security policy, EDR, container runtime security |
| TOCTOU-safe | Yes for numbers; arguments in user memory are **not** checked | Yes | Yes (objects, not user pointers) |

::: tip
They **combine**: a container typically gets a seccomp profile **and** an AppArmor/SELinux profile, and a BPF-LSM-based agent can enforce host-wide rules on top.
:::


## Falco {.xdense}

::: columns
::: {.column width="56%"}
- **Runtime threat detection** for hosts, containers and Kubernetes: a rules engine on top of a stream of system calls
- Created by **Sysdig** (2016); **CNCF graduated project** (2024)
- Upstream: <https://falco.org> · <https://github.com/falcosecurity/falco> — **Apache-2.0** (the eBPF probes in `falcosecurity/libs` are dual GPL-2.0/MIT)
- **Drivers** (how events are captured):
  - `modern_ebpf`: CO-RE program, embedded in the binary, needs **BTF** and a kernel **≥ 5.8** (ring buffer) — the recommended driver
  - `kmod`: kernel module, for old kernels
  - `ebpf`: legacy (non-CO-RE) probe, built per kernel — **deprecated**
- Plugins add other sources: Kubernetes audit logs, AWS CloudTrail, GitHub, Okta...
:::
::: {.column width="44%"}
```sh
# Helm, on Kubernetes
helm repo add falcosecurity \
  https://falcosecurity.github.io/charts
helm install falco falcosecurity/falco \
  -n falco --create-namespace \
  --set driver.kind=modern_ebpf

# Host package: select the engine
# in /etc/falco/falco.yaml
#   engine:
#     kind: modern_ebpf
sudo falco -o engine.kind=modern_ebpf
```
:::
:::

## Falco: rules {.xcode .xdense}

::: columns
::: {.column width="62%"}
```yaml
- list: allowed_bpf_loaders
  items: [falco, tetragon, cilium-agent, systemd, bpftool]

- rule: Shell spawned in a container
  desc: An interactive shell was started inside a container
  condition: >
    spawned_process and container
    and proc.name in (bash, sh, zsh, dash) and proc.tty != 0
  output: >
    Shell in container (user=%user.name container=%container.name
    image=%container.image.repository cmd=%proc.cmdline)
  priority: WARNING
  tags: [container, shell, mitre_execution]

- rule: Unexpected BPF program load
  desc: A process outside the allow-list used the bpf() system call
  condition: evt.type = bpf and not proc.name in (allowed_bpf_loaders)
  output: bpf() called (proc=%proc.name pid=%proc.pid parent=%proc.pname user=%user.name)
  priority: CRITICAL
  tags: [host, ebpf]
```
:::
::: {.column width="38%"}
- `spawned_process` and `container` are **macros** from the default rule set; `list`, `macro` and `rule` are the three building blocks
- Fields: `proc.*`, `fd.*`, `user.*`, `container.*`, `k8s.*`, `evt.*` — `falco --list` prints them all
- Output channels: stdout, file, syslog, program, HTTP, gRPC; **falcosidekick** forwards alerts to 50+ targets (Slack, Loki, Elasticsearch, SIEMs); **Falco Talon** reacts (terminate a pod, label it...)
:::
:::

## Tetragon {.xdense}

::: columns
::: {.column width="52%"}
- **Security observability and runtime enforcement**, from the Cilium project (Isovalent, now Cisco)
- Upstream: <https://tetragon.io> · <https://github.com/cilium/tetragon> — **Apache-2.0** (user space), BPF code GPL-2.0
- Works on Kubernetes **and** standalone (systemd service, container)
- Needs **BTF**; works best on recent kernels (several features need 5.x; `Override` needs `CONFIG_BPF_KPROBE_OVERRIDE`)
- Key idea: **filtering and enforcement happen in the kernel**, from **TracingPolicy** resources: only matching events reach user space, and actions run synchronously
- Default events without any policy: **process execution and exit**, with full ancestry and Kubernetes identity
- Output: JSON events (file, gRPC), Prometheus metrics; `tetra` CLI
:::
::: {.column width="48%"}
```sh
# Kubernetes
helm repo add cilium https://helm.cilium.io
helm install tetragon cilium/tetragon \
  -n kube-system

# Stream events in compact form
kubectl exec -ti -n kube-system \
  ds/tetragon -c tetragon -- \
  tetra getevents -o compact

# Manage policies (standalone or in-pod)
tetra tracingpolicy add policy.yaml
tetra tracingpolicy list
```
:::
:::

## Tetragon: a TracingPolicy with in-kernel enforcement {.xcode .xdense}

::: columns
::: {.column width="62%"}
```yaml
apiVersion: cilium.io/v1alpha1
kind: TracingPolicy
metadata:
  name: protect-etc-shadow
spec:
  kprobes:
  - call: "security_file_permission"      # LSM entry point, called on read/write
    syscall: false
    args:
    - index: 0
      type: "file"                        # Tetragon resolves the full path
    - index: 1
      type: "int"                         # mask: MAY_READ = 4, MAY_WRITE = 2
    selectors:
    - matchArgs:
      - index: 0
        operator: "Equal"
        values: ["/etc/shadow"]
      - index: 1
        operator: "Equal"
        values: ["2"]
      matchBinaries:
      - operator: "NotIn"
        values: ["/usr/sbin/chpasswd", "/usr/bin/passwd"]
      matchActions:
      - action: Sigkill                     # kill the writer, in the kernel
```
:::
::: {.column width="38%"}
- Other actions: `Override` (return an error from the hooked function — needs an error-injectable function), `Signal`, `Post` (default), `FollowFD`, `NotifyEnforcer`...
- Also: `tracepoints:`, `uprobes:`, `lsmhooks:`, `matchNamespaces`, `matchCapabilities`, `podSelector`, `TracingPolicyNamespaced`
:::
:::

## Tetragon: restricting the bpf() system call {.xcode .xdense}

::: columns
::: {.column width="62%"}
```yaml
apiVersion: cilium.io/v1alpha1
kind: TracingPolicy
metadata:
  name: deny-unexpected-bpf-prog-load
spec:
  kprobes:
  - call: "sys_bpf"
    syscall: true                         # Tetragon resolves the arch-specific symbol
    args:
    - index: 0
      type: "int"                         # bpf() command
    selectors:
    - matchArgs:
      - index: 0
        operator: "Equal"
        values: ["5"]                     # BPF_PROG_LOAD
      matchBinaries:
      - operator: "NotIn"
        values: ["/usr/bin/tetragon", "/usr/bin/cilium-agent", "/usr/lib/systemd/systemd"]
      matchActions:
      - action: Override                  # the syscall returns -EPERM, nothing is loaded
        argError: -1
```
:::
::: {.column width="38%"}
- System call entry points are **error-injectable**, so `Override` works without a kernel module; check `CONFIG_BPF_KPROBE_OVERRIDE=y`
- Deploy it first with `action: Post` (observe), review the events, then switch to `Override`
- Adjust the binary paths to your distribution and agents
:::
:::

## Tracee {.xdense .xcode}

::: columns
::: {.column width="52%"}
- **Runtime security and forensics** from **Aqua Security**
- Upstream: <https://github.com/aquasecurity/tracee> · docs <https://aquasecurity.github.io/tracee/> — **Apache-2.0** (user space), GPL-2.0 (eBPF)
- CO-RE eBPF, needs **BTF** (or an embedded BTF from BTFhub)
- Hundreds of **events**: system calls, LSM hooks (`security_file_open`, `security_bpf_prog`...), network, and **derived** events
- **Signatures** (behavioral detections, written in Go or Rego) produce findings such as fileless execution, code injection, kernel module loading, hooking of the syscall table
- **Policies** (YAML) select scopes (container, process, UID...) and events
- **Forensics**: optional capture of written files, executed binaries and network packets
:::
::: {.column width="48%"}
```sh
docker run --name tracee -it --rm \
  --pid=host --cgroupns=host --privileged \
  -v /etc/os-release:/etc/os-release-host:ro \
  -v /var/run:/var/run:ro \
  aquasec/tracee:latest

# trace selected events
tracee --events execve,security_file_open

# run with a policy file
tracee --policy ./policy.yaml
```

```yaml
apiVersion: tracee.aquasec.com/v1beta1
kind: Policy
metadata:
  name: bpf-activity
  annotations:
    description: watch BPF usage
spec:
  scope:
    - global
  rules:
    - event: security_bpf_prog
    - event: bpf_attach
```
:::
:::

## KubeArmor {.dense}

::: columns
::: {.column width="50%"}
- **Runtime enforcement for Kubernetes** workloads (and VMs, bare metal): process, file, network and capability rules per pod
- Created by AccuKnox; **CNCF sandbox** project
- Upstream: <https://kubearmor.io> · <https://github.com/kubearmor/KubeArmor> — **Apache-2.0**
- **Enforcement back ends**, selected per node: **BPF LSM** (preferred when `bpf` is an active LSM), **AppArmor**, **SELinux** (limited); eBPF is used for **visibility** and alerts in all cases
- Policy kinds: `KubeArmorPolicy` (pod), `KubeArmorHostPolicy` (node), `KubeArmorClusterPolicy`
- Actions: `Allow` (allow-list mode), `Audit`, `Block`
- CLI `karmor`: `karmor install`, `karmor probe` (shows the active enforcer), `karmor logs`
:::
::: {.column width="50%"}
```yaml
apiVersion: security.kubearmor.com/v1
kind: KubeArmorPolicy
metadata:
  name: block-package-managers
  namespace: default
spec:
  selector:
    matchLabels:
      app: nginx
  process:
    matchPaths:
    - path: /usr/bin/apt
    - path: /usr/bin/apt-get
    - path: /usr/bin/dpkg
  file:
    matchDirectories:
    - dir: /etc/nginx/
      readOnly: true
      recursive: true
  action: Block
```
:::
:::

## Pulsar, Sysmon for Linux and other agents {.xdense .tight}

| Tool | What it is | Upstream · license | Status | Notes |
|---|---|---|---|---|
| **Pulsar** | Modular runtime security agent written in **Rust**, aimed at **embedded and IoT** devices (small footprint, cross-compiled) | <https://github.com/exein-io/pulsar> · Apache-2.0 (eBPF probes GPL-2.0) | Active | Modules: process, file, network monitors, **rules engine**, threat logger; daemon `pulsard`, CLI `pulsar monitor` |
| **Sysmon for Linux** | Port of Windows **Sysmon**: process, network and file events filtered by an **XML config**, logged to syslog | <https://github.com/microsoft/SysmonForLinux> · MIT; eBPF library **SysinternalsEBPF** | Active | `sysmon -accepteula -i config.xml`; read logs with `sysmonLogView`; same config schema as on Windows |
| **bpflock** | Locks down Linux machines with BPF LSM profiles (kernel modules, BPF, kernel image access) | <https://github.com/linux-lock/bpflock> · Apache-2.0 | **Experimental, inactive** since 2022 | Good reading material for BPF LSM policies |
| **lockc** | BPF LSM policies for containers (Rancher) | `rancher-sandbox/lockc` | **Archived** | KubeArmor and Tetragon cover it today |

Pulsar rule (YAML, from the upstream documentation):

```yaml
- name: read-sensitive-file-untrusted
  type: FileOpened
  condition: header.image != "/usr/sbin/sshd" AND payload.filename == "/etc/shadow"
```

## Falco, Tetragon, Tracee, KubeArmor compared {.xdense .tight}

| | **Falco** | **Tetragon** | **Tracee** | **KubeArmor** |
|---|---|---|---|---|
| Main goal | Threat **detection** | Observability **+ enforcement** | Detection **+ forensics** | **Enforcement** (least privilege) |
| Event source | Syscalls (modern eBPF), plugins | kprobes, tracepoints, uprobes, LSM hooks — chosen by policy | Syscalls, LSM hooks, kernel events | LSM (BPF LSM / AppArmor / SELinux) + eBPF telemetry |
| Where rules run | User space | **Kernel** (selectors) + user space | User space (signatures), kernel (scopes) | **Kernel** (LSM) |
| Can block | No (react through Talon / response tools) | **Yes**: `Sigkill`, `Override` | No (detection) | **Yes**: `Block` |
| Policy format | YAML rules (lists, macros, conditions) | `TracingPolicy` CRD | YAML policies, Go/Rego signatures | `KubeArmorPolicy` CRDs |
| Kubernetes context | Yes (metadata enrichment) | Yes (native, pod selectors) | Yes | Yes (native) |
| Governance | CNCF graduated | Cilium (CNCF graduated) sub-project | Aqua Security, open source | CNCF sandbox |
| Best for | Broad, mature detection rule set, SIEM integration | Low-overhead deep visibility, inline kill | Investigations, behavioral signatures | Hardening pods with allow-lists |

::: tip
Choose by **what you need to do with an event**: alert (Falco, Tracee), prevent (KubeArmor, Tetragon, BPF LSM), or investigate (Tracee captures, Tetragon process ancestry). Many teams run one detector and one enforcer.
:::

## systemd: eBPF-backed sandboxing for every service {.dense .tight}

systemd attaches **cgroup BPF** and **BPF LSM** programs to a unit's cgroup — no custom code needed:

| Directive | Mechanism | Since |
|---|---|---|
| `IPAddressAllow=`, `IPAddressDeny=` | cgroup `skb` ingress/egress filter | v235 |
| `IPIngressFilterPath=`, `IPEgressFilterPath=` | Your own pinned cgroup `skb` program | v243 |
| `SocketBindAllow=`, `SocketBindDeny=` | cgroup `bind4`/`bind6` hooks | v249 |
| `RestrictNetworkInterfaces=` | cgroup `skb` program | v250 |
| `RestrictFileSystems=` | **BPF LSM** (needs `bpf` among the active LSMs) | v250 |
| `DevicePolicy=`, `DeviceAllow=` | cgroup v2 **device** program | (cgroup v2) |
| `BPFProgram=` | Attach any pinned BPF program to the unit's cgroup | v249 |

## systemd: a sandboxed service unit {.code}

```ini
[Service]
IPAddressDeny=any
IPAddressAllow=localhost 10.0.0.0/8
RestrictNetworkInterfaces=lo eth0
SocketBindDeny=any
SocketBindAllow=tcp:8080
RestrictFileSystems=@basic-api ext4
DevicePolicy=closed
DeviceAllow=/dev/null rw
```

```sh
sudo systemctl daemon-reload && sudo systemctl restart myapp
sudo bpftool cgroup tree /sys/fs/cgroup/system.slice/myapp.service   # the programs systemd attached
```

`systemd-analyze security <unit>` scores the exposure of a service; `systemd-analyze filesystems` lists the file system groups (`@basic-api`, `@network`...) usable in `RestrictFileSystems=`.


## Threat model of eBPF itself {.dense}

::: columns
::: column
### Who can do what

- **Unprivileged user**: on most distributions, **cannot** load programs (`unprivileged_bpf_disabled`); historically could load socket filters — the main source of verifier exploits
- **Container with `CAP_BPF`/`CAP_SYS_ADMIN`**, `privileged: true`: can load tracing programs that **see the whole host**, not only the container
- **Root on the host**: already owns the machine; eBPF gives **stealthier, more persistent** means than a kernel module, without signing requirements
:::
::: column
### Assets at risk

- **Confidentiality**: kernel memory, other processes' memory, TLS plaintext, credentials
- **Integrity**: user memory, system call return values, network traffic
- **Availability**: dropping packets (XDP/tc), killing processes
- **Detection**: tampering with what security tools see
:::
:::

::: warn
A BPF loading capability given to a container or a monitoring agent is effectively **host root**. Treat BPF-capable workloads as part of your **trusted computing base**.
:::

## Risk classes (defensive view) {.dense .tight}

| Risk class | What makes it possible | Mitigation |
|---|---|---|
| **Writing user memory** | `bpf_probe_write_user()` helper (tracing programs) | Kernel logs every load using it; blocked by lockdown `integrity`; audit for it |
| **Changing system call results** | `bpf_override_return()` (`CONFIG_BPF_KPROBE_OVERRIDE`, error-injectable functions only), `fmod_ret` programs | Disable `CONFIG_BPF_KPROBE_OVERRIDE` where unused; monitor program types |
| **Reading secrets** | kprobes/uprobes on crypto libraries (OpenSSL `SSL_read`/`SSL_write`), `bpf_probe_read_*()` | Lockdown `confidentiality`; restrict `CAP_PERFMON`; inventory uprobes (`bpftool perf`) |
| **Hiding activity** | Programs that filter data returned to user space, pinned objects without a visible process | Inventory from boot, audit logs shipped off-host, compare views |
| **Signals and packets** | `bpf_send_signal()`, XDP/tc drop and redirect | Restrict `CAP_NET_ADMIN`; review XDP/tc attachments (`bpftool net`) |
| **Verifier bugs** | Incorrect bounds or pointer tracking → out-of-bounds kernel access (e.g. CVE-2020-8835, CVE-2021-3490, CVE-2022-23222) | Keep kernels patched; **no unprivileged BPF**; `bpf_jit_harden` |
| **Speculative execution** | Spectre-v1/v4 gadgets through BPF code (e.g. CVE-2021-33624) | Verifier mitigations are on for unprivileged programs; disable unprivileged BPF |

Public proof-of-concept eBPF rootkits exist: assume an attacker with root **will** consider eBPF, and make it **visible**.

## Detection and auditing: inventory with bpftool {.code}

```sh
sudo bpftool prog show            # every loaded program: id, type, name, tag, load time, uid, map ids, pids
sudo bpftool map show             # maps (look for unexpected large or pinned maps)
sudo bpftool link show            # links: what each program is attached to
sudo bpftool net show             # XDP and tc programs per interface, flow dissector, netfilter
sudo bpftool perf show            # kprobes, uprobes and tracepoints with their owning process
sudo bpftool cgroup tree          # programs attached to cgroups (device, sock, skb, sysctl, lsm_cgroup)
sudo bpftool struct_ops show      # struct_ops programs (TCP congestion control, sched_ext)
sudo find /sys/fs/bpf -ls         # pinned objects: survive the loader process

# Which programs use a risky helper?
for id in $(sudo bpftool prog show -j | jq '.[].id'); do
  sudo bpftool prog dump xlated id "$id" 2>/dev/null \
    | grep -q -e probe_write_user -e override_return && echo "check program $id"
done
```

- `pids` in `bpftool prog show` names the processes holding a reference; a program with **no pid**, no pin and no link owner deserves attention
- Build a **baseline** after boot (programs of systemd, Cilium, your agents) and alert on differences

## Detection and auditing: kernel log, audit, agents {.dense}

- **Kernel log**: loading a program that uses `bpf_probe_write_user()` prints a warning:

```text
<comm>[<pid>] is installing a program with bpf_probe_write_user helper that may corrupt user memory!
```

- **Linux audit** (since **5.8**): `AUDIT_BPF` records (type **1334**) on every program **load and unload**

```text
type=BPF msg=audit(1733421600.123:412): prog-id=57 op=LOAD
type=BPF msg=audit(1733421650.456:419): prog-id=57 op=UNLOAD
```

  - Correlate with the `SYSCALL` record of the same event to get the process; a rule on the syscall itself: `auditctl -a always,exit -F arch=b64 -S bpf -k bpf`
- **Agents**: Falco (`evt.type = bpf`), Tracee events `security_bpf`, `security_bpf_prog`, `bpf_attach`, Tetragon policies on `security_bpf*` hooks, a BPF LSM program on the `bpf` hook
- Ship these logs **off the host**: an attacker with BPF on the host can tamper with local collection

## Responding to an unknown BPF program {.xdense}

1. **Preserve evidence before touching anything** (from a trusted shell, ideally with tools from read-only media):
   - `bpftool prog show -j`, `map show -j`, `link show -j`, `net show -j`, `perf show -j`, `cgroup tree`
   - For the suspect program: `bpftool prog dump xlated id N` and `dump jited id N`, `bpftool map dump id M`, `bpftool btf dump id B`
   - `find /sys/fs/bpf -ls`, `dmesg`, audit logs (`ausearch -m BPF`), the owning processes (`pids` field)
2. **Identify persistence**: pinned objects in bpffs, systemd units or cron jobs that reload the program, modified binaries
3. **Contain**: isolate the host from the network (from the hypervisor or switch if XDP/tc programs are suspected), stop the owning process
4. **Remove**: unpin objects (`rm /sys/fs/bpf/...`), detach links (`bpftool link detach id N` in recent bpftool), detach XDP/tc (`ip link set dev X xdp off`, `tc filter del ...`). A program disappears when its **last reference** (fd, pin, link, attachment) is gone
5. **Recover**: reboot clears every non-persistent program; rebuild the host from a known-good image if root was compromised
6. **Learn**: add the missing detection (audit `BPF` events, `bpf()` rules) and restrict who can load programs

::: warn
Root on a compromised host can lie to local tools, including `bpftool`. Trust **off-host** logs and out-of-band analysis (memory acquisition, hypervisor) for high-stakes investigations.
:::

## Hardening checklist: kernel knobs {.dense .tight}

| Setting | Recommended | Effect |
|---|---|---|
| `kernel.unprivileged_bpf_disabled` | **1** or **2** | 0: unprivileged allowed; **1**: disabled until reboot (cannot be reset); **2**: disabled, admin can change it (default with `CONFIG_BPF_UNPRIV_DEFAULT_OFF`, 5.16+) |
| `net.core.bpf_jit_enable` | 1 | JIT on; `CONFIG_BPF_JIT_ALWAYS_ON` removes the interpreter (Spectre gadget) |
| `net.core.bpf_jit_harden` | **1** (2 for high assurance) | **Constant blinding** for unprivileged (1) or all (2) programs; 2 has a performance cost |
| `net.core.bpf_jit_kallsyms` | Default, or 0 on high-assurance hosts | Exposes JIT image addresses in `/proc/kallsyms` (needed by `perf` to symbolize BPF stacks) |
| `kernel.kptr_restrict` | 1 or 2 | Hides kernel addresses |
| `kernel.perf_event_paranoid` | ≥ 2 | Limits perf events for unprivileged users |
| Lockdown `integrity` | With Secure Boot | Denies `bpf_probe_write_user()` |
| Lockdown `confidentiality` | High-security hosts | Also denies reading kernel memory from BPF (`bpf_probe_read_kernel()`...) — **breaks most tracing tools** |
| `CONFIG_BPF_KPROBE_OVERRIDE` | Off unless needed | Removes `bpf_override_return()` |

```sh
sysctl kernel.unprivileged_bpf_disabled net.core.bpf_jit_harden
cat /sys/kernel/security/lockdown          # e.g. none [integrity] confidentiality
```

## Hardening checklist: privileges and delegation {.xdense}

::: columns
::: column
### Least privilege

- Give **`CAP_BPF`** plus only what the program type needs, instead of `CAP_SYS_ADMIN` (5.8+):
  - tracing: `CAP_BPF` + `CAP_PERFMON`
  - networking: `CAP_BPF` + `CAP_NET_ADMIN`
- Load once, then **drop capabilities** in the agent; keep only the map file descriptors it needs
- Protect `/sys/fs/bpf` (bpffs) permissions: pinned maps are an API
- Use an **LSM policy on the `bpf` hooks** to allow only known loaders
:::
::: column
### BPF token (Linux 6.9)

- Delegates a **subset** of BPF to an unprivileged container, without global capabilities
- Defined by **bpffs mount options** set by a privileged parent: `delegate_cmds`, `delegate_maps`, `delegate_progs`, `delegate_attachs`
- The workload creates a token from that bpffs (`BPF_TOKEN_CREATE`) inside its **user namespace**; libbpf uses it automatically (`bpf_token_path`, `LIBBPF_BPF_TOKEN_PATH`)
- LSMs can still veto token creation and use
:::
:::

### Signed BPF programs

- **Linux 6.18** merged support for **signed BPF programs**: a signed **loader** program verifies the hash of the real program and its maps, signature checked at `BPF_PROG_LOAD`
- The policy side (requiring signatures, IPE/LSM integration) was **still being extended** at the time of writing: check <https://docs.kernel.org/bpf/signing.html> for your kernel

## Hardening checklist: containers and Kubernetes {.dense}

- **Default seccomp profiles** (Docker, containerd, CRI-O `RuntimeDefault`) **block `bpf()`** unless the container gets `CAP_SYS_ADMIN` or `CAP_BPF`. In Kubernetes, set `seccompProfile: {type: RuntimeDefault}` — it is **not** the default for pods unless the kubelet enables it
- **Pod Security Standards**: the `baseline` profile already forbids `privileged`, `hostPID`, `hostNetwork` and capabilities such as `BPF`, `SYS_ADMIN`, `PERFMON`; enforce it with Pod Security Admission labels:

```yaml
metadata:
  labels:
    pod-security.kubernetes.io/enforce: baseline     # or restricted
```

- Only **infrastructure DaemonSets** (CNI, security agents) should be allowed to load BPF: isolate them in dedicated namespaces with explicit exemptions, and review their RBAC
- Never mount `/sys/fs/bpf`, `/sys/kernel/debug` or `/sys/kernel/tracing` into application pods
- Watch for **new** BPF-capable workloads with an admission policy (Kyverno, Gatekeeper, `ValidatingAdmissionPolicy`) and with runtime detection (`bpf()` calls from unexpected processes)
- Keep node kernels **patched**: verifier CVEs are fixed in stable kernels; prefer distributions with live patching for nodes

## Building a defense in depth with eBPF {.dense}

| Layer | Control | eBPF role |
|---|---|---|
| Kernel attack surface | seccomp profiles, unprivileged BPF off, lockdown | seccomp uses **cBPF**; eBPF itself restricted |
| Service sandbox | systemd `IPAddressDeny=`, `RestrictFileSystems=`, `SocketBindAllow=` | **cgroup BPF**, **BPF LSM** |
| Workload policy | KubeArmor, Tetragon enforcement, custom BPF LSM | **Synchronous** deny or kill in the kernel |
| Network policy | Cilium network policies, XDP/tc filtering | Per-identity L3–L7 filtering (see networking sections) |
| Detection | Falco, Tracee, Tetragon, Sysmon for Linux, Pulsar | Low-overhead telemetry with container context |
| Audit of BPF | audit `type=BPF`, `bpftool` inventory, `bpf()` rules | Make eBPF misuse **visible** |
| Response | falcosidekick + Talon, Tetragon `Sigkill`, SIEM playbooks | Fast, automated containment |

::: tip
Start in **audit mode** (Falco alerts, KubeArmor `Audit`, Tetragon `Post`), measure false positives, then move the **stable** rules to enforcement.
:::

## Security: further reading {.dense}

- Kernel documentation — BPF LSM: <https://docs.kernel.org/bpf/prog_lsm.html> · BPF signing: <https://docs.kernel.org/bpf/signing.html> · Landlock: <https://docs.kernel.org/userspace-api/landlock.html> · seccomp: <https://docs.kernel.org/userspace-api/seccomp_filter.html>
- KP Singh, *Kernel Runtime Security Instrumentation* (KRSI), Linux Security Summit North America 2019
- ControlPlane, *eBPF Security Threat Model*, published by the Linux Foundation (2021) — local copy in `references/library/`
- NCC Group, security assessment of eBPF commissioned by the eBPF Foundation (2024): <https://ebpf.foundation/> — local copy in `references/library/`
- Falco documentation: <https://falco.org/docs/> · Tetragon: <https://tetragon.io/docs/> · Tracee: <https://aquasecurity.github.io/tracee/> · KubeArmor: <https://docs.kubearmor.io/>
- systemd resource control and sandboxing: `man systemd.resource-control`, `man systemd.exec`
- Kubernetes Pod Security Standards: <https://kubernetes.io/docs/concepts/security/pod-security-standards/>

# XXII. Kernel Extensibility, Testing and Operations

## Beyond hooks: eBPF as a kernel extension mechanism {.xdense .tight}

Sections I–XVI used eBPF to **observe** (kprobes, tracepoints) and to **filter or redirect packets** (XDP, tc). Since 5.6 the kernel also lets BPF **implement kernel interfaces**:

| Mechanism | Kernel | What BPF replaces or extends |
|---|---|---|
| `struct_ops` — TCP congestion control | 5.6 | A full `tcp_congestion_ops` (e.g. `bpf_cubic`, `bpf_dctcp` in the selftests) |
| BPF iterators | 5.8 | `/proc`-style dumps of tasks, files, sockets, map elements |
| BPF LSM | 5.7 | Security hooks (see section XXI) |
| HID-BPF | 6.3 (`struct_ops` since 6.11) | Fix or remap input devices without a driver |
| Netfilter programs | 6.4 | Netfilter hooks, next to nftables |
| `sched_ext` | 6.12 | The **CPU scheduler** itself |
| BPF qdisc (`struct_ops`) | 6.16 | Queueing disciplines (FIFO, fq_codel written in BPF) |

::: tip
The pattern is always the same: the kernel defines an **ops table** (a struct of function pointers), the verifier checks each BPF function against its prototype through **BTF**, and the subsystem keeps a **safe fallback** if the BPF implementation misbehaves.
:::

## struct_ops: how it works

![](diagrams/j-struct-ops.svg)

- The ops table is the **value** of a `BPF_MAP_TYPE_STRUCT_OPS` map; registering it = creating a **link** on that map (link-based struct_ops: kernel 6.4, libbpf ≥ 1.2, section `.struct_ops.link`)
- The kernel reaches the BPF functions through **trampolines**: the call cost is close to a regular indirect call

## struct_ops: a TCP congestion control in BPF {.xcode .xdense}

::: columns
::: column
```c
#include "vmlinux.h"
#include <bpf/bpf_helpers.h>
#include <bpf/bpf_tracing.h>
char LICENSE[] SEC("license") = "GPL";

SEC("struct_ops")
void BPF_PROG(lm_init, struct sock *sk) { }

SEC("struct_ops")
__u32 BPF_PROG(lm_ssthresh, struct sock *sk)
{
    const struct tcp_sock *tp = (void *)sk;
    __u32 half = tp->snd_cwnd >> 1;
    return half > 2 ? half : 2;      /* Reno */
}

SEC("struct_ops")
void BPF_PROG(lm_cong_avoid, struct sock *sk,
              __u32 ack, __u32 acked)
{
    struct tcp_sock *tp = (void *)sk;
    if (tp->snd_cwnd < tp->snd_ssthresh)
        tp->snd_cwnd += acked;       /* slow start */
    else
        tp->snd_cwnd += 1;           /* simplified */
}
```
:::
::: column
```c
SEC("struct_ops")
__u32 BPF_PROG(lm_undo_cwnd, struct sock *sk)
{
    return ((struct tcp_sock *)sk)->snd_cwnd;
}

SEC(".struct_ops.link")
struct tcp_congestion_ops lm_cc = {
    .init       = (void *)lm_init,
    .ssthresh   = (void *)lm_ssthresh,
    .cong_avoid = (void *)lm_cong_avoid,
    .undo_cwnd  = (void *)lm_undo_cwnd,
    .name       = "lm_cc",
};
```

```sh
# register it, then select it
sudo bpftool struct_ops register lm_cc.bpf.o /sys/fs/bpf
sudo bpftool struct_ops show
sysctl net.ipv4.tcp_available_congestion_control
sudo sysctl -w net.ipv4.tcp_congestion_control=lm_cc
# per socket: setsockopt(fd, IPPROTO_TCP,
#                        TCP_CONGESTION, "lm_cc", 5);
```

In C: `bpf_map__attach_struct_ops(skel->maps.lm_cc)` returns a `bpf_link`. Complete examples: `tools/testing/selftests/bpf/progs/bpf_cubic.c`, `bpf_dctcp.c`.
:::
:::

## sched_ext: the extensible scheduler class {.dense}

::: columns
::: column
- Merged in **Linux 6.12** (`CONFIG_SCHED_CLASS_EXT=y`, needs BTF and `CONFIG_BPF_JIT`); maintainers Tejun Heo and David Vernet; designed at Meta and Google
- A scheduler is a `struct sched_ext_ops` implemented in BPF and loaded by a user-space program
- **Safety net**: if the BPF scheduler errors out, leaves a runnable task waiting too long (watchdog, at most 30 s) or the admin presses **SysRq-S**, the kernel unloads it and **all tasks go back to the fair class** — the system keeps running
- Use cases: latency-sensitive desktops and games, per-workload policies (layered), fast experimentation without rebooting
:::
::: column
```sh
# Is it available, what is loaded?
cat /sys/kernel/sched_ext/state      # enabled | disabled
cat /sys/kernel/sched_ext/root/ops   # name of the scheduler

# Run a scheduler: it stays active while the process runs
sudo scx_bpfland            # Ctrl-C = back to the default scheduler

# Emergency: SysRq-S restores the fair class
echo s | sudo tee /proc/sysrq-trigger
```

Kernel-side documentation: `Documentation/scheduler/sched-ext.rst` and the minimal C schedulers in `tools/sched_ext/` (`scx_simple`, `scx_qmap`, `scx_central`, `scx_flatcg`).
:::
:::

## sched_ext: scheduling flow

![](diagrams/j-sched-ext.svg)

- **DSQ** (dispatch queue): FIFO or priority (vtime) queue; every CPU has a **local DSQ** it runs tasks from, plus one **global DSQ**
- The BPF scheduler only decides **where and when** tasks are queued; the kernel still does context switching, load tracking and preemption

## sched_ext: a minimal scheduler {.xcode .xdense}

::: columns
::: column
```c
/* Global FIFO, modeled on scx_simple.bpf.c */
#include <scx/common.bpf.h>
char _license[] SEC("license") = "GPL";

s32 BPF_STRUCT_OPS(lm_select_cpu, struct task_struct *p,
                   s32 prev_cpu, u64 wake_flags)
{
    bool is_idle = false;
    s32 cpu = scx_bpf_select_cpu_dfl(p, prev_cpu, wake_flags,
                                     &is_idle);
    if (is_idle)   /* idle CPU: run there directly */
        scx_bpf_dsq_insert(p, SCX_DSQ_LOCAL, SCX_SLICE_DFL, 0);
    return cpu;
}

void BPF_STRUCT_OPS(lm_enqueue, struct task_struct *p,
                    u64 enq_flags)
{
    scx_bpf_dsq_insert(p, SCX_DSQ_GLOBAL, SCX_SLICE_DFL,
                       enq_flags);
}

SCX_OPS_DEFINE(lm_ops, .select_cpu = (void *)lm_select_cpu,
                       .enqueue    = (void *)lm_enqueue,
                       .name       = "lm_fifo");
```
:::
::: column
- `scx_bpf_dsq_insert()` was called `scx_bpf_dispatch()` in 6.12; it was renamed in **6.13** — the `scx/common.bpf.h` compatibility headers hide the difference
- Without an `ops.dispatch()`, CPUs consume the global DSQ automatically
- The user-space side opens the skeleton, calls `bpf_map__attach_struct_ops(skel->maps.lm_ops)` and waits; exiting the process unregisters the scheduler
- Real schedulers add: per-CPU or per-LLC DSQs, `vtime` ordering (`scx_bpf_dsq_insert_vtime()`), CPU idle tracking, user-space control loops through maps

::: warn
A scheduler can starve tasks it forgets to queue: the watchdog will kill it, but test in a VM first (see "Multi-kernel testing").
:::
:::
:::

## The sched-ext/scx project {.xdense .tight}

<https://github.com/sched-ext/scx> — schedulers and tools, GPL-2.0; BPF side in C, user space mostly in **Rust** (`scx_utils`, `scx_rustland_core`). Packaged by Arch, CachyOS, Fedora, Ubuntu and others as `scx-scheds` or similar.

| Scheduler | Idea | Typical use |
|---|---|---|
| `scx_bpfland` | Prioritizes interactive tasks (frequent voluntary sleeps), vruntime-based | Desktops, gaming, mixed loads |
| `scx_lavd` | Latency-criticality And Virtual Deadline; core compaction for power saving | Gaming (Steam Deck origin), laptops |
| `scx_rusty` | Multi-domain (per LLC) load balancing done in Rust user space | Servers, multi-socket |
| `scx_layered` | Tasks grouped into **layers** (by cgroup, comm, …) with per-layer policies, from a JSON config | Production hosts with known workloads |
| `scx_flash` | Fairness and predictable latency based on CPU usage | Low-latency, audio, real-time-ish |
| `scx_rustland` | Scheduling decisions taken in a Rust **user-space** process | Prototyping, teaching |
| `scx_simple`, `scx_central`, … | Minimal examples (moved to `tools/sched_ext` and a separate C examples repo) | Learning |

```sh
sudo scx_lavd --help                    # every scheduler has its own options
sudo systemctl enable --now scx_loader  # D-Bus service (org.scx.Loader) to start/switch schedulers
```

## HID-BPF: fixing input devices without a driver {.dense}

::: columns
::: column
- Kernel **6.3** (`CONFIG_HID_BPF`); rewritten on top of `struct_ops` (`struct hid_bpf_ops`) in **6.11**
- A BPF program sees and can **rewrite HID reports** and the **report descriptor** of one device — the classic fix for a mouse or tablet that declares wrong axes, buttons or ranges
- Programs can be **shipped with the kernel** (`drivers/hid/bpf/progs/`) or installed by **udev-hid-bpf**, which loads the right object when a matching device appears
- Upstream tooling: <https://gitlab.freedesktop.org/libevdev/udev-hid-bpf> (GPL-2.0 BPF programs)
:::
::: column
```c
/* Shape of a HID-BPF fix (kernel >= 6.11) */
SEC("struct_ops/hid_rdesc_fixup")
int BPF_PROG(fix_rdesc, struct hid_bpf_ctx *hctx)
{
    __u8 *data = hid_bpf_get_data(hctx, 0, 4096);
    if (!data)
        return 0;
    data[39] = 0x31;  /* patch one descriptor byte */
    return 0;         /* 0 = keep the original size */
}

SEC(".struct_ops.link")
struct hid_bpf_ops my_fix = {
    .hid_rdesc_fixup = (void *)fix_rdesc,
};
```

The loader sets `hid_id` in the ops table to the device to bind to; udev-hid-bpf does it from `HID_BPF_CONFIG` matches.
:::
:::

## BPF iterators: dump kernel objects your way {.xcode .xdense}

::: columns
::: column
```c
// SPDX-License-Identifier: GPL-2.0
#include "vmlinux.h"
#include <bpf/bpf_helpers.h>
#include <bpf/bpf_tracing.h>

char LICENSE[] SEC("license") = "GPL";

SEC("iter/task")
int dump_task(struct bpf_iter__task *ctx)
{
    struct seq_file *seq = ctx->meta->seq;
    struct task_struct *t = ctx->task;

    if (!t)                 /* end of iteration */
        return 0;
    if (ctx->meta->seq_num == 0)
        BPF_SEQ_PRINTF(seq, "    PID COMM\n");
    BPF_SEQ_PRINTF(seq, "%7d %s\n", t->pid, t->comm);
    return 0;
}
```

```sh
sudo bpftool iter pin task_iter.bpf.o /sys/fs/bpf/tasks
sudo cat /sys/fs/bpf/tasks       # runs the program
sudo rm /sys/fs/bpf/tasks
```
:::
::: column
- Kernel **5.8**; each `read()` of the pinned file (or of an fd from `bpf_iter_create()`) walks the objects and calls the program once per object, writing to a **seq_file**
- Targets: `task`, `task_file`, `task_vma`, `bpf_map`, `bpf_map_elem`, `bpf_prog`, `bpf_link`, `tcp`, `udp`, `unix`, `netlink`, `ipv6_route`, `ksym`, `cgroup`, …
- Uses:
  - **custom `/proc` files**: exactly the fields you need, no parsing of text
  - **map dumps** with formatting done in the kernel
  - **consistent snapshots** of sockets (`iter/tcp` can call `bpf_setsockopt()` on each socket since 5.14)
- The iterator does not hold locks for the whole walk: results are per-object consistent, not globally atomic
:::
:::

## cgroup BPF: per-container policies {.xdense .tight .xcode}

| Section (libbpf) | Kernel | Decides |
|---|---|---|
| `cgroup_skb/ingress`, `cgroup_skb/egress` | 4.10 | Allow/drop packets of the cgroup's sockets (systemd `IPAddressAllow=`/`IPAddressDeny=`) |
| `cgroup/sock_create` | 4.10 | Socket creation (family, type, protocol) |
| `cgroup/dev` | 4.15 | Device node access — the **cgroup v2 replacement for `devices.allow`** (systemd `DeviceAllow=`, container runtimes) |
| `cgroup/connect4`, `cgroup/bind4`, `cgroup/sendmsg4`, … | 4.17 | Rewrite or refuse addresses: transparent proxying, socket-level load balancing (Cilium), `SocketBindAllow=` |
| `cgroup/sysctl` | 5.2 | Reads/writes of `/proc/sys` from the cgroup |
| `cgroup/getsockopt`, `cgroup/setsockopt` | 5.3 | Socket options (enforce or emulate options) |

::: columns
::: column
```c
SEC("cgroup/dev")
int devfilter(struct bpf_cgroup_dev_ctx *ctx)
{
    short type = ctx->access_type & 0xFFFF;
    /* deny /dev/mem (char 1:1), allow the rest */
    if (type == BPF_DEVCG_DEV_CHAR &&
        ctx->major == 1 && ctx->minor == 1)
        return 0;
    return 1;
}
```
:::
::: column
```sh
sudo bpftool prog load devfilter.bpf.o /sys/fs/bpf/devfilter
sudo bpftool cgroup attach /sys/fs/cgroup/test \
     device pinned /sys/fs/bpf/devfilter multi
sudo bpftool cgroup tree        # what is attached where
```
Attach flags: `override`, `multi` (`BPF_F_ALLOW_MULTI`); programs of parent cgroups also run.
:::
:::

## Netfilter BPF programs (6.4) {.dense}

::: columns
::: column
- `SEC("netfilter")` programs attach **directly to a netfilter hook** (`NF_INET_PRE_ROUTING` … `POST_ROUTING`) with a **priority**, next to nftables chains and conntrack
- Context: `struct bpf_nf_ctx` (`state` = hook state, `skb`); return `NF_ACCEPT` or `NF_DROP`
- Attach with a **link**: `bpf_program__attach_netfilter()` (libbpf ≥ 1.3) and `struct bpf_netfilter_opts` (`pf`, `hooknum`, `priority`, `flags` — see section XIV)
- Can use conntrack kfuncs (`bpf_skb_ct_lookup()`, …) to make stateful decisions
:::
::: column
```c
#define NF_DROP   0
#define NF_ACCEPT 1

SEC("netfilter")
int drop_tcp_9999(struct bpf_nf_ctx *ctx)
{
    struct sk_buff *skb = ctx->skb;
    struct iphdr iph;
    struct tcphdr th;

    if (bpf_probe_read_kernel(&iph, sizeof(iph),
                              skb->head + skb->network_header))
        return NF_ACCEPT;
    if (iph.protocol != IPPROTO_TCP)
        return NF_ACCEPT;
    if (bpf_probe_read_kernel(&th, sizeof(th),
            skb->head + skb->network_header + iph.ihl * 4))
        return NF_ACCEPT;
    return th.dest == bpf_htons(9999) ? NF_DROP : NF_ACCEPT;
}
```

:::
:::

## Other extension points: status at a glance {.dense .tight}

| Area | Status | Notes |
|---|---|---|
| **BPF qdisc** (`Qdisc_ops` via struct_ops) | Merged in **6.16** | Selftests implement FIFO and fq; complements `tc` classifiers |
| **bpftune** (Oracle) | Production tool | Daemon that watches TCP, neighbor tables, netns, sysctls with BPF and **auto-tunes** them; <https://github.com/oracle/bpftune>, GPL-2.0, packaged in Oracle Linux; `systemctl enable --now bpftune`, decisions logged to syslog |
| **fuse-bpf** | **Not merged upstream** | Out-of-tree patch set used in Android to short-circuit FUSE operations; upstream gained the simpler FUSE *passthrough* (6.9, no BPF) instead |
| **io_uring + BPF** | Proposals only | Several RFCs over the years; nothing merged in mainline at the time of writing |
| **`sched_ext` for Android/ChromeOS** | Experiments | Out-of-tree work; mainline support since 6.12 |
| **Memory management** (`memcg` / OOM policies in BPF) | RFCs | Discussed at LSF/MM; check LWN before relying on it |

::: warn
Before planning a product on a "BPF can now do X" announcement, check **which kernel release merged it** (`git tag --contains <commit>` or the KernelNewbies changelog) — many proposals never land.
:::

## Modern BPF programming: loops {.xcode .dense}

::: columns
::: column
**1. Bounded loops** (5.3) — the verifier simulates every iteration:
```c
for (int i = 0; i < 64; i++) { … }
```
Cheap to write, but verification cost grows with the bound.

**2. `bpf_loop()` helper** (5.17) — the callback is verified **once**:
```c
static long cb(__u64 idx, void *ctx)
{
    struct stats *s = ctx;
    s->sum += idx;
    return 0;            /* 1 = break */
}
…
struct stats s = {};
bpf_loop(1 << 20, cb, &s, 0);
```
:::
::: column
**3. Open-coded iterators** (6.4) — `bpf_iter_num_*` kfuncs, wrapped by the `bpf_for()` macro:
```c
int i, sum = 0;
bpf_for(i, 0, 1000) {
    sum += i;
}
/* also: bpf_repeat(N), bpf_for_each(task, …) (6.7+) */
```

**4. `may_goto` / `can_loop`** (6.9) — the verifier accepts the loop because a hidden budget breaks it at run time:
```c
while (can_loop) {
    if (done(node)) break;
    node = next(node);
}
```

`bpf_for()` and `bpf_repeat()` are in libbpf's `bpf_helpers.h` (libbpf ≥ 1.2); `can_loop` comes from the selftests' `bpf_experimental.h`.
:::
:::

## Modern BPF programming: timers, workqueues, dynptrs {.xcode .dense}

::: columns
::: column
**`bpf_timer`** (5.15) — run a callback later, in softirq context:
```c
struct elem { struct bpf_timer t; };
struct {
    __uint(type, BPF_MAP_TYPE_ARRAY);
    __uint(max_entries, 1);
    __type(key, int);
    __type(value, struct elem);
} timers SEC(".maps");

static int expire(void *map, int *key, struct elem *e)
{
    /* e.g. age out conntrack entries */
    return 0;
}

int key = 0;
struct elem *e = bpf_map_lookup_elem(&timers, &key);
if (e) {
    bpf_timer_init(&e->t, &timers, CLOCK_MONOTONIC);
    bpf_timer_set_callback(&e->t, expire);
    bpf_timer_start(&e->t, 1000000000ULL /* 1 s */, 0);
}
```
:::
::: column
**`bpf_wq`** (6.10) — like `bpf_timer` but runs in a **sleepable** workqueue context (`bpf_wq_init()`, `bpf_wq_set_callback()`, `bpf_wq_start()`): may call sleepable kfuncs. First user: HID-BPF.

**Dynptrs** (5.19+) — a pointer **plus its size**, checked at run time instead of by the verifier:
```c
struct bpf_dynptr ptr;
if (bpf_ringbuf_reserve_dynptr(&rb, len, 0, &ptr))
    goto discard;             /* len known only at run time */
bpf_dynptr_write(&ptr, 0, buf, len, 0);
bpf_ringbuf_submit_dynptr(&ptr, 0);
```
Also `bpf_dynptr_from_skb()` / `_from_xdp()` (6.3) to parse packets without manual bounds checks, and `bpf_dynptr_slice()`.
:::
:::

## Modern BPF programming: kptrs, objects, arena {.dense}

::: columns
::: column
- **kptrs** (5.19 / 6.0): map values can hold **kernel pointers** (`struct task_struct __kptr *`); referenced kptrs are moved in and out with `bpf_kptr_xchg()`, so the verifier tracks who owns the reference
- **Allocated objects** (6.2): `bpf_obj_new()` / `bpf_obj_drop()` allocate program-defined types; with them come **linked lists** (`bpf_list_push_back()`, 6.2) and **red-black trees** (`bpf_rbtree_add()`, 6.3), protected by a `bpf_spin_lock` — enough to build priority queues inside a scheduler
- **Refcounted objects** (6.4): `bpf_refcount_acquire()`, one node in a list *and* a tree
:::
::: column
- **BPF arena** (6.9, `BPF_MAP_TYPE_ARENA`): a sparse memory region **shared by the BPF program and user space** at the same virtual addresses — real pointers, so ordinary data structures (hash tables, trees) can be written in C and read by both sides; needs a recent LLVM for the `__arena` address-space casts
- **kfuncs** (5.13+) are how all of the above is exposed: kernel functions marked callable from BPF, **not a stable ABI** (unlike helpers)

::: tip
Most of these APIs come with ready-to-use macros in `tools/testing/selftests/bpf/bpf_experimental.h` — read it, and the matching selftests, before using a new kfunc.
:::
:::
:::

## Why testing eBPF is different {.dense}

- The **verifier** is part of the compiler pipeline: a program that compiles may still be **rejected**, and the result depends on the **kernel version** and the **LLVM version**
- Programs run **in the kernel**: unit tests need root (or `CAP_BPF` + type-specific capabilities) and a kernel with the features you use
- Behavior depends on **kernel data structures**: CO-RE relocations make it portable, but a field can be renamed or removed (`task_struct.state` → `__state` in 5.14)
- Production fleets mix kernels: the program that works on your 6.12 laptop must also load on 5.15 servers

![](diagrams/j-ci.svg)

## BPF_PROG_TEST_RUN: run a program on crafted input {.xcode .xdense}

::: columns
::: column
```c
/* Unit test for an XDP program that drops ICMP */
#include <assert.h>
#include <arpa/inet.h>
#include <linux/if_ether.h>
#include <linux/ip.h>
#include <linux/bpf.h>
#include <bpf/libbpf.h>
#include "simple_filter.skel.h"

int main(void)
{
    struct simple_filter_bpf *skel;
    unsigned char pkt[64] = {0};
    struct ethhdr *eth = (void *)pkt;
    struct iphdr *ip = (void *)(eth + 1);

    eth->h_proto = htons(ETH_P_IP);
    ip->version = 4;
    ip->ihl = 5;
    ip->protocol = IPPROTO_ICMP;
    ip->tot_len = htons(sizeof(pkt) - sizeof(*eth));

    skel = simple_filter_bpf__open_and_load();
    assert(skel);
```
:::
::: column
```c
    LIBBPF_OPTS(bpf_test_run_opts, opts,
        .data_in      = pkt,
        .data_size_in = sizeof(pkt),
        .repeat       = 1,
    );
    int fd = bpf_program__fd(skel->progs.xdp_filter);
    int err = bpf_prog_test_run_opts(fd, &opts);

    assert(err == 0);
    assert(opts.retval == XDP_DROP);   /* verdict */

    ip->protocol = IPPROTO_UDP;        /* 2nd case */
    err = bpf_prog_test_run_opts(fd, &opts);
    assert(opts.retval == XDP_PASS);

    simple_filter_bpf__destroy(skel);
    return 0;
}
```

- The program **is not attached** anywhere: no interface, no traffic
- Outputs: `retval`, modified packet (`data_out`), context (`ctx_out`), and average `duration` in ns with `repeat` > 1 — a micro-benchmark for free
- Program name `xdp_filter` = your function name in the skeleton
:::
:::

## BPF_PROG_TEST_RUN: what can be tested {.dense .tight}

| Program types | Input | Kernel |
|---|---|---|
| `xdp`, `tc` (`sched_cls`/`sched_act`), `cgroup_skb`, socket filters, `lwt_*` | Packet bytes (+ optional `__sk_buff`/`xdp_md` context) | 4.12 onward |
| `flow_dissector` | Packet bytes | 5.0 |
| `raw_tp` | Context (arguments array), optional `cpu` | 5.10 |
| `fentry`/`fexit`/`fmod_ret` | Triggered through the `bpf_fentry_test*()` kernel functions (selftests style) | 5.5 |
| `syscall` | Context only; runs sleepable, can call `bpf_sys_bpf()` | 5.14 |
| `sk_lookup` | Context (`struct bpf_sk_lookup`) | 5.16 |
| `netfilter` | Context with an skb | 6.4 |
| XDP **live frames** (`BPF_F_TEST_XDP_LIVE_FRAMES`) | Packets really **transmitted/redirected**: used by `xdp-trafficgen` | 5.18 |

Patterns that work well:

- **Table-driven tests**: one packet per case, generated with Scapy (`bytes(Ether()/IP()/ICMP())`) and stored as C arrays or files
- Check **side effects in maps** after the run (`bpf_map_lookup_elem()` on counters), and **reset maps** between cases
- Keep **parsing logic in `static __always_inline` functions** in a header: they can also be compiled and fuzzed in user space

## veristat: measure what the verifier sees {.xcode .xdense}

::: columns
::: column
```sh
# Stats for every program in one or more objects (needs root: it loads them)
sudo veristat simple_filter.bpf.o execsnoop.bpf.o

File                Program     Verdict  Duration (us)  Insns  States  Peak states
------------------  ----------  -------  -------------  -----  ------  -----------
simple_filter.bpf.o xdp_filter  success             53     38       3            3
execsnoop.bpf.o     handle_exec success            412    263      21           21

# Compare two builds (e.g. LLVM 17 vs 19, or before/after a refactor)
sudo veristat -o csv old/*.bpf.o > old.csv
sudo veristat -o csv new/*.bpf.o > new.csv
veristat -C old.csv new.csv          # diff of insns/states per program

# Only selected columns, verbose verifier log for one program
sudo veristat -e file,prog,verdict,insns prog.bpf.o
sudo veristat -v -f xdp_filter simple_filter.bpf.o
```
:::
::: column
- Origin: `tools/testing/selftests/bpf/veristat.c` (Andrii Nakryiko, 2022); standalone mirror with releases: <https://github.com/libbpf/veristat>
- **Insns** = instructions *processed* by the verifier (limit: 1 million), not program size; **States** = verifier states explored
- Put it in CI: fail the build when a program's processed instructions grow by more than X % — this catches complexity explosions **before** a kernel rejects the program
- The kernel's own BPF CI runs veristat on Cilium, Meta and selftests objects for every patch

(Numbers above are illustrative.)
:::
:::

## Reading the verifier log (1/2): getting it {.xcode .dense}

```c
/* libbpf: ask for the log of one program */
char log[64 * 1024];
bpf_program__set_log_level(skel->progs.xdp_filter, 1);
bpf_program__set_log_buf(skel->progs.xdp_filter,
                         log, sizeof(log));
/* or for the whole object */
LIBBPF_OPTS(bpf_object_open_opts, o,
            .kernel_log_level = 1 | 4);
```

| `log_level` | Content |
|---|---|
| 1 | Instructions on the failing path + register state at the error |
| 2 | Every instruction of every explored path (huge) |
| 4 (`BPF_LOG_STATS`) | Statistics only: processed insns, states, time |

`sudo bpftool -d prog load prog.bpf.o /sys/fs/bpf/p` prints libbpf debug output **and** the verifier log.

```text
0: (61) r2 = *(u32 *)(r1 +0)   ; R1=ctx() R2_w=pkt(r=0)
1: (61) r3 = *(u32 *)(r1 +4)   ; R3_w=pkt_end()
2: (71) r0 = *(u8 *)(r2 +12)
invalid access to packet, off=12 size=1, R2(id=0,off=12,r=0)
R2 offset is outside of the packet
processed 3 insns (limit 1000000) max_states_per_insn 0 total_states 0 peak_states 0
```
Read it bottom-up: the error, then the register state (`r=0`: **0 bytes proven readable**), then the instruction that needed a `data + 13 > data_end` check.

## Reading the verifier log (2/2): common errors {.dense}

Typical messages and their usual cause:

- `invalid access to packet, off=14 size=20, R2(…r=0)` — no `data + len > data_end` check before the read
- `R1 invalid mem access 'scalar'` — dereferencing a value the verifier does not know is a pointer (missing NULL check after `bpf_map_lookup_elem()`)
- `math between pkt pointer and register with unbounded min value` — an offset computed from packet data without bounds (`if (off > 64) return …`)
- `back-edge from insn X to Y` — a loop on an old kernel (< 5.3)
- `BPF program is too large. Processed 1000001 insn` — complexity limit: split with tail calls or use `bpf_loop()`
- `Unreleased reference id=3` — `bpf_sk_lookup_tcp()` / `bpf_ringbuf_reserve()` without the matching release/submit
- `R0 !read_ok` — the program does not set a return value on every path

## Multi-kernel testing: virtme-ng and vmtest {.xdense .code}

::: columns
::: column
### virtme-ng (`vng`)

- <https://github.com/arighi/virtme-ng> — GPL-2.0; boots a kernel in QEMU/KVM **in seconds**, with the host file system mounted read-only (copy-on-write) — no disk image to build
- `pip install virtme-ng` or distribution package

```sh
vng --build                 # build the kernel tree in $PWD
vng                         # boot it, shell in the VM
vng -r                      # boot the host's running kernel
vng -r v6.6 -- ./tests.sh   # boot an upstream release
                            # (Ubuntu mainline build)
vng --verbose --exec 'sudo ./test_progs -t xdp'
```
:::
::: column
### vmtest

- <https://github.com/danobi/vmtest> — Apache-2.0, Rust; runs a command **in a VM with a given kernel image**, mapping the current directory
- Designed for CI (a GitHub Action, `danobi/vmtest-action`, exists)

```sh
vmtest -k ./bzImage-6.1 "sudo ./unit_tests"

# vmtest.toml: one target per kernel
[[target]]
name = "6.1"
kernel = "./kernels/bzImage-6.1"
command = "/mnt/vmtest/unit_tests"
```

### Kernel selftests helper

`tools/testing/selftests/bpf/vmtest.sh -- ./test_progs -t bpf_cookie` builds a kernel with the right config and runs the selftests in QEMU.
:::
:::

## Kernel BPF selftests and libbpf CI {.xdense .code}

::: columns
::: column
```sh
cd linux/tools/testing/selftests/bpf
make -j$(nproc)            # needs recent clang, pahole
sudo ./test_progs -t xdp   # tests whose name contains "xdp"
sudo ./test_progs -a ringbuf -a 'tc_*'   # allowlist
sudo ./test_progs -b bpf_cookie          # denylist
sudo ./test_progs -j       # run in parallel
sudo ./test_verifier       # verifier unit tests (insns)
sudo ./test_maps
```

- ~1000 test programs in `progs/`: the **best documentation** of any BPF feature — every kfunc or program type ships with its selftest
:::
::: column
- **libbpf CI** (<https://github.com/libbpf/ci>): GitHub Actions used by the libbpf, bpftool and kernel BPF trees; builds kernels and runs the selftests on x86-64, arm64 and s390x
- **Kernel Patchwork + BPF CI**: every patch sent to `bpf@vger.kernel.org` is tested before review

### A CI matrix for your own project

```yaml
strategy:
  matrix:
    kernel: ["5.15", "6.1", "6.6", "6.12"]
steps:
  - uses: actions/checkout@v4
  - run: make            # pinned clang version
  - run: ./ci/fetch-kernel.sh ${{ matrix.kernel }}
  - run: vmtest -k bzImage "sudo ./unit_tests"
```
(`fetch-kernel.sh` = your own script: distribution kernels or mainline builds.)
:::
:::

## LLVM and toolchain pitfalls {.dense .tight}

| Pitfall | Symptom | Remedy |
|---|---|---|
| Different clang ⇒ different code | Program accepted with clang 17, rejected with clang 19 (or the opposite) | **Pin** the clang version in CI; compare with veristat |
| Optimizer moves or merges bounds checks | `invalid access to packet` although the check is in the source | Recheck right before access, `barrier_var(x)`, `volatile`, simpler expressions |
| BPF CPU version (`-mcpu=v1..v4`) | Load fails on old kernels | `v2`/`v3` (JMP32, ALU32) need kernel ≥ 5.1; `v4` (sign-extension, `bswap`, 32-bit jumps) needs 6.6 and LLVM ≥ 18 — set `-mcpu` explicitly |
| Missing `-g` | `CO-RE relocations not found`, no BTF, no source in `bpftool prog dump` | Always compile with `-g -O2` |
| Wrong `-D__TARGET_ARCH_*` | `PT_REGS_PARM1` reads garbage | Match the target architecture (x86, arm64, riscv, s390, …) |
| `vmlinux.h` from a newer kernel | Field exists at build time, fails at load time | Use `bpf_core_field_exists()` and fallback code (next section) |
| Static functions not inlined | `too many args`, stack limit (512 bytes) | `static __always_inline`, or global functions (verified separately, 5.6+) |

## retsnoop: why did the kernel return -EINVAL? {.xcode .xdense}

::: columns
::: column
- <https://github.com/anakryiko/retsnoop> — BSD-2-Clause, by Andrii Nakryiko (Meta); static binaries in the releases
- Traces **entry functions** and the kernel functions they call, and prints the **call stack where an error was produced** — perfect to understand a failing `bpf()` syscall, `setsockopt()`, `mount()`…
- Uses fentry/fexit and kprobe.multi; can add **LBR** (last branch records) to see which branch led to the error

```sh
# Why does loading my program fail?
sudo retsnoop -e '*sys_bpf' -a 'bpf_*' -a 'btf_*' -a 'check_*'

# Function call trace instead of only error stacks
sudo retsnoop -e '*sys_bpf' -a 'bpf_*' -T   # recent releases

```
:::
::: column
```text
$ sudo retsnoop -e '*sys_bpf' -a 'bpf_*' -a 'check_*'
Receiving data...
12:01:07.330 -> 12:01:07.331 TID/PID 4242/4242 (loader/loader):
                 entry_SYSCALL_64_after_hwframe+0x63
                 do_syscall_64+0x38
    ! 4us [-EACCES] __x64_sys_bpf
    ! 4us [-EACCES] __sys_bpf
    ! 3us [-EACCES] bpf_prog_load
    ! 2us [-EACCES] bpf_check
    ! 1us [-EACCES] do_check_main
```
(Output shape shown for illustration.)

`-e` = entry glob (where tracing starts), `-a` = additional functions to watch; options and output format: `retsnoop --help` and the project README.
:::
:::

## Debugging in production: printk, ring buffer, streams {.dense .tight}

| Channel | How | Pros | Cons |
|---|---|---|---|
| `bpf_printk()` | `bpftool prog tracelog` / `/sys/kernel/tracing/trace_pipe` | Zero setup | **Global** pipe shared by every program, slow (formatting in kernel), 3 args (`bpf_trace_vprintk()` 5.16: more) — debug only |
| Ring buffer events | `BPF_MAP_TYPE_RINGBUF` (5.8) read by your agent | Structured, fast, per application, ordering across CPUs | You write the reader |
| BPF **standard streams** | `bpf_stream_printk(BPF_STDERR, …)`; read with `bpftool prog tracelog stderr id N` | **Per-program** stdout/stderr; the kernel writes errors there too (e.g. may_goto timeouts, arena faults) with `bpf_stream_print_stack()` | Kernel **6.17+**, recent bpftool/libbpf |
| Counters in maps | Per-CPU array of error/drop reasons, `bpftool map dump` | Always on, almost free | No detail per event |
| `bpftool prog profile` | `prog profile id 42 duration 5 cycles instructions llc_misses` | Hardware counters for one program | Needs perf events (`CAP_PERFMON`) |

::: tip
Ship programs with an **error-counter map** indexed by reason (`ERR_PARSE`, `ERR_MAP_FULL`, …): it turns "packets disappear" into a number you can export.
:::

## Packaging CO-RE applications {.dense}

::: columns
::: column
- **Compile once**: the BPF object is embedded in the binary by the **skeleton** (`bpftool gen skeleton`) — no `.o` file to ship
- **Link libbpf statically**: `make -C libbpf/src BUILD_STATIC_ONLY=1` then link `libbpf.a -lelf -lz` (or a fully static binary with musl, as bpftool and retsnoop do) — no dependency on the distribution's libbpf version
- **BTF on the target**: CO-RE needs `/sys/kernel/btf/vmlinux` (`CONFIG_DEBUG_INFO_BTF=y`: default on RHEL ≥ 8.2, Ubuntu ≥ 20.10, Debian ≥ 11, Fedora ≥ 31)
- **Kernels without BTF**: use **BTFHub** (<https://github.com/aquasecurity/btfhub>, archive of BTF files for older distribution kernels) and reduce them to what your program uses:
:::
::: column
```sh
# Minimal BTF for one object and one kernel (~kB instead of MB)
bpftool gen min_core_btf \
    4.18.0-305.el8.x86_64.btf \
    min-4.18.0-305.btf \
    prog.bpf.o
```

```c
/* At run time: use it only if the kernel has no BTF */
LIBBPF_OPTS(bpf_object_open_opts, opts,
    .btf_custom_path = access("/sys/kernel/btf/vmlinux", R_OK)
                       ? "/usr/lib/myapp/btf/min-current.btf"
                       : NULL);
skel = myapp_bpf__open_opts(&opts);
```

Go equivalent: `bpf2go` (cilium/ebpf) embeds the object; `btf.LoadSpec()` for custom BTF.
:::
:::

## Feature probing and graceful degradation {.code}

::: columns
::: column
**On the command line**

```sh
bpftool feature probe kernel | less   # everything
bpftool feature probe kernel macros prefix MYAPP_ \
    > features.h                      # as #defines
bpftool feature list_builtins helpers
```

**From the loader (libbpf ≥ 0.7)**

```c
if (libbpf_probe_bpf_prog_type(BPF_PROG_TYPE_LSM, NULL) != 1) {
    /* no BPF LSM: fall back to kprobe-based monitoring */
    bpf_program__set_autoload(skel->progs.lsm_file_open, false);
} else {
    bpf_program__set_autoload(skel->progs.kp_file_open, false);
}
if (libbpf_probe_bpf_map_type(BPF_MAP_TYPE_RINGBUF, NULL) != 1)
    use_perf_buffer = true;
```
`bpf_program__set_autoload()` must be called **before** `__load()`.
:::
::: column
**Inside the BPF program (CO-RE)**

```c
struct task_struct___old { long state; } __attribute__((preserve_access_index));

static __always_inline long task_state(struct task_struct *t)
{
    if (bpf_core_field_exists(t->__state))      /* 5.14+ */
        return BPF_CORE_READ(t, __state);
    return BPF_CORE_READ((struct task_struct___old *)t, state);
}

extern int LINUX_KERNEL_VERSION __kconfig;
extern bool CONFIG_BPF_LSM __kconfig __weak;

/* kfunc that may not exist on older kernels */
extern void bpf_rcu_read_lock(void) __ksym __weak;
…
if (bpf_ksym_exists(bpf_rcu_read_lock))
    bpf_rcu_read_lock();
```

Dead branches are removed by the verifier: code for a missing field or kfunc never runs, so the program still loads.
:::
:::

## Lifecycle: pinning, links and zero-downtime upgrades {.xdense}

![](diagrams/j-upgrade.svg){style="max-height:38mm"}

- **Links** (`bpf_link`) own the attachment: closing the last fd **detaches**. Pin the link (`bpf_link__pin()`) to keep the program attached after the agent exits; `rm` the pin to detach
- **Maps keep state across upgrades** when pinned: `__uint(pinning, LIBBPF_PIN_BY_NAME)` in the map definition + `pin_root_path` in open options = the new version **reuses** the existing map (same fd) instead of creating an empty one
- **Atomic replacement**: `bpf_link__update_program(link, new_prog)` swaps the program behind an XDP, tcx, cgroup or iterator link without detaching — no packet sees "no program"
- **Tail-call dispatch** is another upgrade path: update one slot of a `PROG_ARRAY` to replace one stage of a pipeline

::: warn
If the map **layout** changes between versions (new field in a value), a pinned map cannot be reused: libbpf fails with `-EINVAL` when the definitions do not match. Version map names (`conntrack_v2`) and migrate explicitly.
:::

## bpfman: an eBPF manager for Linux and Kubernetes {.xdense .xcode}

::: columns
::: column
- <https://bpfman.io> — <https://github.com/bpfman/bpfman>; formerly **bpfd**; started at Red Hat; **CNCF Sandbox** project since **June 2024**; Rust daemon/CLI, Go Kubernetes operator; Apache-2.0 (sample BPF code GPL-2.0/BSD-2-Clause)
- **One privileged component** loads programs; applications only get the map pins they need → less privilege in application pods
- **Bytecode images**: BPF objects packaged and signed as **OCI images**, pulled from a registry like containers
- **Multi-program XDP and tc** with priorities (uses the libxdp dispatcher model)
- Shipped in OpenShift as the **eBPF Manager Operator** (Technology Preview at the time of writing)
:::
::: column
```sh
# Node level (CLI talks to the bpfman daemon)
sudo bpfman list
sudo bpfman get <PROGRAM_ID>
sudo bpfman unload <PROGRAM_ID>
# load from a file or an OCI image: see `bpfman load --help`
```

```yaml
# Kubernetes (bpfman-operator, v1alpha1 API of the 0.4/0.5 releases)
apiVersion: bpfman.io/v1alpha1
kind: XdpProgram
metadata:
  name: xdp-counter
spec:
  bpffunctionname: xdp_stats
  nodeselector: {}
  interfaceselector:
    primarynodeinterface: true
  priority: 55
  bytecode:
    image:
      url: quay.io/bpfman-bytecode/go-xdp-counter:latest
```
The CRD API is still evolving (newer releases group programs in `BpfApplication` objects): check the version you deploy.
:::
:::

## Running eBPF agents on Kubernetes (1/2): DaemonSet {.xcode}

```yaml
apiVersion: apps/v1
kind: DaemonSet
spec:
  template:
    spec:
      hostPID: true        # uprobes / /proc of host processes
      hostNetwork: true    # XDP/tc on host interfaces
      containers:
      - name: agent
        securityContext:
          privileged: false
          capabilities:
            add: [BPF, PERFMON, NET_ADMIN, SYS_RESOURCE]
            # + SYS_ADMIN for some program types / older kernels
            # + SYS_PTRACE to read other processes' memory
        volumeMounts:
        - { name: bpffs,   mountPath: /sys/fs/bpf,
            mountPropagation: Bidirectional }
        - { name: tracefs, mountPath: /sys/kernel/tracing }
        - { name: btf,     mountPath: /sys/kernel/btf,
            readOnly: true }
      volumes:
      - { name: bpffs,   hostPath: { path: /sys/fs/bpf } }
      - { name: tracefs, hostPath: { path: /sys/kernel/tracing } }
      - { name: btf,     hostPath: { path: /sys/kernel/btf } }
```

## Running eBPF agents on Kubernetes (2/2): notes {.dense}

- `CAP_BPF` and `CAP_PERFMON` exist since **5.8**; on older kernels the agent needs `CAP_SYS_ADMIN` (in practice `privileged: true`)
- `Bidirectional` propagation on `/sys/fs/bpf` makes pins created by the agent **visible on the host** and survive pod restarts — this is how Cilium keeps the datapath up during upgrades
- Some runtimes need the **seccomp profile** to allow `bpf()` and `perf_event_open()` (the default Docker profile blocks them without `CAP_SYS_ADMIN`/`CAP_BPF`)
- AppArmor/SELinux may also deny `bpf` operations: check audit logs
- Mount `/sys/kernel/debug` only if you really use debugfs (old kernels exposed tracing there)
- Prefer **one** BPF agent per concern per node; give it CPU and memory **limits** — a busy ring buffer consumer is a real workload

## Sharing hooks: multi-program and multi-tenant {.dense .tight}

| Hook | Several programs? | How to cooperate |
|---|---|---|
| XDP (native) | **One** program per interface in the kernel | **libxdp** dispatcher (xdp-tools, `freplace`): `xdp-loader load -p 10 eth0 a.o`, `xdp-loader status`; programs chained by priority and `XDP_PASS` |
| tc (legacy `cls_bpf`) | Yes, ordered by `prio`/`handle` | Coordinate priorities; `tc filter show dev eth0 ingress` |
| **tcx** (6.6) | Yes, **multi-program** (`bpf_mprog`) | `BPF_F_BEFORE`/`BPF_F_AFTER` + `relative_fd`; `expected_revision` to avoid races between agents |
| cgroup programs | With `BPF_F_ALLOW_MULTI` | Parent and child cgroup programs all run; `bpftool cgroup tree` |
| kprobe, tracepoint, fentry, LSM | Yes, unlimited | Independent; LSM verdicts combine (any deny wins) |
| `struct_ops` (sched_ext, TCP CC) | One active scheduler; one CC per socket | Choose at deployment time |

::: warn
Two agents that both "own" XDP on `eth0` without libxdp will **detach each other** at every restart. Inventory first: `bpftool net`, `bpftool prog show`, `ip link show eth0`.
:::

## Resource limits and memory accounting {.dense}

::: columns
::: column
- **Before 5.11**: BPF memory charged against `RLIMIT_MEMLOCK` — loaders called `setrlimit(RLIMIT_MEMLOCK, RLIM_INFINITY)`; containers needed `CAP_SYS_RESOURCE` or a large `ulimit -l`
- **Since 5.11**: maps and programs are charged to the **memory cgroup** of the creating process — they count against the pod/container **memory limit**
- libbpf ≥ 1.0 bumps `RLIMIT_MEMLOCK` **only** when it detects that the kernel lacks memcg accounting
:::
::: column
Sizing rules:

- `PERCPU_*` maps: memory × **number of possible CPUs** (`/sys/devices/system/cpu/possible`)
- Hash maps are **preallocated** by default: `max_entries` × entry size even when empty; `BPF_F_NO_PREALLOC` trades memory for allocation cost
- `LRU_HASH` evicts instead of failing when full — right for conntrack-like tables
- Ring buffer size: power of two, multiple of the page size; size it for **peak rate × consumer latency**
- `bpftool map show` prints `memlock` per map: sum it in your capacity planning
:::
:::

## Monitoring BPF itself {.xcode .xdense}

<!-- sample output below is illustrative -->

::: columns
::: column
```sh
# Run-time statistics (small overhead: enable when needed)
sudo sysctl -w kernel.bpf_stats_enabled=1
sudo bpftool prog show id 42
  42: xdp  name xdp_filter  tag 3b185187f1855c4c  gpl
        run_time_ns 81632  run_cnt 1032
        loaded_at 2025-11-22T10:12:03+0100  uid 0
        xlated 296B  jited 172B  memlock 4096B  map_ids 18
sudo sysctl -w kernel.bpf_stats_enabled=0

# Inventory of everything attached on the host
sudo bpftool prog show; sudo bpftool map show
sudo bpftool link show; sudo bpftool net
sudo bpftool cgroup tree; sudo bpftool perf
sudo bpftool struct_ops show
```
`run_time_ns / run_cnt` = average cost per run (here ≈ 79 ns).
:::
::: column
### bpftop

- <https://github.com/Netflix/bpftop> — Apache-2.0, Netflix, Rust
- `top`-like view of **all BPF programs**: runs per second, average run time, **total CPU %** of each program
- Enables stats with `BPF_ENABLE_STATS` only while it runs, then disables them

```sh
sudo bpftop        # press 'q' to quit
```

### What to alert on

- A program's CPU % rising after a release
- Map occupancy close to `max_entries` (use an iterator or a counter)
- Ring buffer **drops** (count failed `bpf_ringbuf_reserve()` in a map)
- Programs disappearing (`bpftool prog show` diff, link count)
:::
:::

## Performance tuning checklist {.dense .tight}

| Area | Do | Avoid |
|---|---|---|
| JIT | `net.core.bpf_jit_enable=1` (forced with `CONFIG_BPF_JIT_ALWAYS_ON`) | Running interpreted programs |
| Maps | **Array** for small integer keys; **per-CPU** maps for counters; LRU for flows | One global hash with a spin lock on the hot path |
| User space ↔ kernel | **Ring buffer** + `bpf_ringbuf_reserve()`/`submit()` (no copy); batch notifications with `BPF_RB_NO_WAKEUP` | `bpf_perf_event_output()` per event on busy CPUs |
| Map reads from user space | `bpf_map_lookup_batch()` / `BPF_MAP_LOOKUP_AND_DELETE_BATCH` (5.6) | One syscall per key on large maps |
| Kernel memory reads | Direct access in BTF-enabled programs (fentry, tp_btf, LSM) | `bpf_probe_read_kernel()` chains in kprobes when a typed hook exists |
| Hook choice | fentry/fexit (trampolines) over kprobes; tracepoints over kprobes for stability; **XDP** before the stack for drops | kprobes on very hot functions without filtering |
| Filtering | Filter **early in the kernel** (PID, cgroup, port) and send aggregates | Sending every event to user space to filter there |
| Configuration | `const volatile` in `.rodata` (constant-folded by the verifier) | Map lookups for values that never change |

## Production readiness checklist {.xdense}

::: columns
::: column
### Build and test

- [ ] Clang version pinned, `-g -O2`, explicit `-mcpu`
- [ ] Skeleton embedded, libbpf static, BTF fallback (BTFHub) if old kernels are supported
- [ ] veristat budget in CI; `BPF_PROG_TEST_RUN` unit tests
- [ ] Tests on **every kernel** of the fleet (vmtest/virtme-ng)
- [ ] Feature probing + fallback paths for optional features

### Security

- [ ] Least privileges: `CAP_BPF` + specific capabilities, not `privileged`
- [ ] `kernel.unprivileged_bpf_disabled=2` (or 1) on hosts
- [ ] Signed artifacts (OCI bytecode images, package signatures)
:::
::: column
### Operations

- [ ] Pinned links and maps, documented paths under `/sys/fs/bpf/<app>/`
- [ ] Upgrade path tested: map reuse, `bpf_link__update_program()`
- [ ] Clean uninstall: removes pins, detaches everything
- [ ] Coordination with other agents on shared hooks (libxdp, tcx)
- [ ] Memory budget (memcg) and ring buffer sizing documented
- [ ] Metrics: run time, CPU %, drops, map occupancy, error counters
- [ ] Runbook: `bpftool prog/map/link/net show`, how to disable the feature in an emergency
:::
:::

## eBPF beyond Linux {.xdense .tight}

| Project | What | License |
|---|---|---|
| **IETF BPF working group** | Standardizes the ISA: **RFC 9669** "BPF Instruction Set Architecture" (October 2024); further documents on conformance groups, ELF and BTF in progress | — |
| **eBPF for Windows** | <https://github.com/microsoft/ebpf-for-windows>: runs eBPF programs on Windows hooks (XDP-like, socket, bind); verifier = **PREVAIL** (abstract interpretation, in user space); JIT via uBPF or native compilation (`bpf2c`) | MIT |
| **uBPF** | <https://github.com/iovisor/ubpf>: user-space eBPF VM (interpreter + x86-64/arm64 JIT), embeddable in applications | Apache-2.0 |
| **rbpf** | <https://github.com/qmonnet/rbpf>: eBPF VM in Rust (also used by Solana's sBPF fork) | Apache-2.0 / MIT |
| **bpftime** | <https://github.com/eunomia-bpf/bpftime>: user-space eBPF runtime for uprobes and syscall hooks without kernel round-trips | MIT |
| **PREVAIL** | <https://github.com/vbpf/ebpf-verifier>: a formally grounded verifier, used by eBPF for Windows | MIT |
| **eBPF Foundation** | Linux Foundation project (2021) that hosts the cross-platform effort and funds research | — |

::: tip
Programs written for the Linux kernel use Linux-specific helpers and program types: "portable eBPF" today means the **instruction set and toolchain**, not the whole program.
:::

## Which tool for which job? (1/2) {.xdense .tight}

| Need | First choice | Alternatives | Section |
|---|---|---|---|
| Answer a one-off question on a live system | **bpftrace** one-liner | BCC tools (`execsnoop`, `opensnoop`, `biolatency`), `perf` | XI, X |
| Ready-made observability tools | **BCC tools** / libbpf-tools | bpftrace `tools/` | X |
| Write a production agent in C | **libbpf** + skeleton + CO-RE | — | XIV |
| Write a production agent in Go | **cilium/ebpf** (`bpf2go`) | libbpfgo | XVII |
| Write a production agent in Rust | **Aya** (pure Rust) | libbpf-rs | XVII |
| Inspect what is loaded, dump programs and maps | **bpftool** | `bpftop`, `ip link`, `tc filter show` | XII, XXII |
| Load XDP/tc by hand, quick tests | **iproute2** (`ip`, `tc`) | bpftool `net attach`, `xdp-loader` | XIII |
| Several XDP programs on one interface | **libxdp / xdp-tools** | bpfman | XIX, XXII |
| Packet drop/DDoS filtering | **XDP** | tc ingress, Netfilter BPF | XIX, XIII |
| Kubernetes networking, load balancing | **Cilium** | Calico eBPF dataplane | XIX |
| Network flow visibility | **Hubble**, Retina | Pixie, Kyanos | XIX, XVI |
| Request latency per connection (HTTP, Redis, MySQL) | **Kyanos** | Pixie, bpftrace | XVI |

## Which tool for which job? (2/2) {.xdense .tight}

| Need | First choice | Alternatives | Section |
|---|---|---|---|
| Continuous CPU profiling | **Parca**, Grafana Pyroscope eBPF agent | `perf`, `profile.bt` | XX |
| Metrics from kernel events into Prometheus | **ebpf_exporter** | custom agent | XX |
| Runtime threat detection | **Falco**, Tetragon | Tracee | XXI |
| Runtime **enforcement** (block, kill) | **Tetragon**, BPF LSM programs | KubeArmor | XXI |
| Per-container device/network policy | **cgroup BPF** (systemd, runtimes) | — | XXII |
| Custom CPU scheduling | **sched_ext** + scx schedulers | — | XXII |
| Custom TCP congestion control | **struct_ops** | — | XXII |
| Fix a quirky input device | **HID-BPF** / udev-hid-bpf | — | XXII |
| Kernel auto-tuning | **bpftune** | manual sysctl | XXII |
| Understand a verifier rejection | `log_level=1`, **veristat -v**, retsnoop | `bpftool -d` | XXII, XV |
| Unit test a program | **BPF_PROG_TEST_RUN** | selftests framework | XXII |
| Test on many kernels | **virtme-ng**, vmtest | QEMU images | XXII |
| Deploy and manage programs on a fleet | **bpfman** | Cilium/Tetragon own loaders | XXII |
| Measure the cost of BPF programs | **bpftop**, `bpf_stats_enabled` | `bpftool prog profile` | XXII |

## Learning path: from first program to kernel contributor {.dense}

::: columns
::: column
### 1. Beginner (days)
- *What Is eBPF?* (Liz Rice, O'Reilly report) — <https://ebpf.io/what-is-ebpf>
- bpftrace one-liners tutorial; BCC `tools/` on your own machine
- Labs 01–06 of this repository

### 2. Developer (weeks)
- *Learning eBPF* (Liz Rice, O'Reilly 2023) + its GitHub code
- libbpf-bootstrap templates — <https://github.com/libbpf/libbpf-bootstrap>
- eunomia **bpf-developer-tutorial**; labs 07–09
- Andrii Nakryiko's blog: CO-RE, ring buffer, BTF — <https://nakryiko.com>
:::
::: column
### 3. Production engineer (months)
- *BPF Performance Tools* (Brendan Gregg, 2019)
- Cilium "BPF and XDP Reference Guide"; xdp-tutorial
- docs.ebpf.io (helpers, kfuncs, program types by kernel version)
- This section: testing, packaging, upgrades, monitoring

### 4. Expert / contributor
- Kernel docs `Documentation/bpf/`, RFC 9669
- BPF selftests (`tools/testing/selftests/bpf/progs/`)
- `bpf@vger.kernel.org` (lore.kernel.org/bpf), LSF/MM/BPF and Linux Plumbers talks
- sched_ext / scx: write a scheduler, measure it
:::
:::

# XXIII. Glossary

## About this glossary

- **140 terms** used in this deck, sorted alphabetically
- Section numbers refer to the agenda; the **Kernel Reference** section (XVIII) has the full tables of program types, maps and helpers
- Kernel versions are the first mainline release with the feature; distribution kernels may backport it

## Glossary: A–B (1/14) {.dense .tight}

| Term | Definition |
|------|---------------|
| **AF_XDP** | Socket family optimized for high-performance packet I/O, fed by an XDP program that redirects packets to user space through an XSKMAP |
| **Arena** | Sparse memory region shared by a BPF program and user space through `mmap()` (6.9+) |
| **Attach point** (hook) | Place in the kernel where an eBPF program runs when an event occurs: kprobe, uprobe, tracepoint, network device, socket, cgroup, LSM hook… |
| **AUDIT_BPF** | Linux audit record type 1334 (5.8) emitted on BPF program load and unload |
| **BCC** (BPF Compiler Collection) | Toolkit and libraries (Python, Lua, C++) that compile embedded C to eBPF at run time with LLVM; ships 100+ ready-made tracing tools |
| **BIG TCP** | GSO/GRO packets larger than 64 KiB (IPv6 5.19, IPv4 6.3) to reduce per-packet stack overhead |
| **BPF** (Berkeley Packet Filter) | Packet filtering virtual machine introduced in BSD in 1992 (McCanne and Jacobson); now called **classic BPF** (cBPF) |
| **BPF arena** | Map type (6.9) providing memory shared by BPF programs and user space at the same addresses |
| **BPF iterator** | Program type (5.8) that walks kernel objects (tasks, files, sockets, map elements) and writes to a seq_file, read via a pinned file |
| **BPF link** | Kernel object (`bpf_link`) that represents the attachment of a program to a hook; the program stays attached as long as the link is referenced (fd or pin) |

## Glossary: B (2/14) {.dense .tight}

| Term | Definition |
|------|---------------|
| **BPF LSM** | LSM that lets privileged users attach eBPF programs to Linux Security Module hooks to audit or deny operations (Linux 5.7) |
| **BPF standard streams** | Per-program stdout/stderr streams (6.17), written with `bpf_stream_printk()` and read with `bpftool prog tracelog` |
| **`bpf()` system call** | The single system call through which user space loads programs, creates and accesses maps, creates links and pins objects (`BPF_PROG_LOAD`, `BPF_MAP_CREATE`, …) |
| **BPF token** | Delegated, scoped BPF permissions derived from a bpffs instance, for unprivileged containers (6.9+) |
| **BPF trampoline** | Generated code that calls fentry/fexit programs directly around a kernel function (5.5+) |
| **bpf-linker** | Linker used by Aya to turn Rust-generated LLVM bitcode into a BPF object |
| **bpf2go** | cilium/ebpf code generator: compiles a BPF C file with clang and generates Go bindings plus the embedded object |
| **bpf_link** | Kernel object that owns a program attachment; closing its last FD (or unpinning it) detaches the program (5.7+) |
| **bpf_mprog** | Kernel framework for ordered multi-program attachment (`BPF_F_BEFORE`/`AFTER`), used by tcx and netkit |
| **`bpf_printk()`** | Debug helper macro wrapping `bpf_trace_printk()`; output goes to `/sys/kernel/tracing/trace_pipe`. Not for production |

## Glossary: B (3/14) {.dense .tight}

| Term | Definition |
|------|---------------|
| **BPF_PROG_TEST_RUN** | `bpf()` command that runs a loaded program on supplied input and returns its verdict and output, without attaching it |
| **bpf_stats** | Kernel run-time statistics of BPF programs (`run_time_ns`, `run_cnt`), enabled with `kernel.bpf_stats_enabled` |
| **bpf_wq** | BPF workqueue (6.10): deferred callback running in sleepable context |
| **bpffs** | Pseudo file system, usually mounted on `/sys/fs/bpf`, where programs, maps and links are **pinned** so they outlive the process that created them |
| **bpfilter** | Project to replace parts of iptables by translating rules into eBPF programs. The in-kernel prototype was **removed** from mainline Linux in 2024; work continues out of tree |
| **bpfman** | eBPF manager (CNCF Sandbox) that loads programs from OCI bytecode images on Linux and Kubernetes |
| **bpftool** | Reference command-line tool, maintained in the kernel tree, to inspect, load, pin, dump and generate code (skeletons, `vmlinux.h`) for eBPF objects |
| **bpftop** | Netflix tool showing run rate, average run time and CPU usage of every loaded BPF program |
| **bpftrace** | High-level tracing language based on eBPF, with awk/C-inspired scripts and one-liners to analyze the system in real time |
| **BTF** (BPF Type Format) | Compact type metadata of the kernel (and of BPF programs) that lets eBPF programs understand kernel structures; the basis of CO-RE portability |

## Glossary: B–D (4/14) {.dense .tight}

| Term | Definition |
|------|---------------|
| **BTFHub** | Aqua Security archive of BTF files extracted from distribution kernels that ship without BTF |
| **CAP_BPF** | Capability (Linux 5.8+) that allows BPF operations without full `CAP_SYS_ADMIN`; combined with `CAP_PERFMON` (tracing) or `CAP_NET_ADMIN` (networking) |
| **cBPF** (classic BPF) | Original 32-bit, 2-register BPF used by tcpdump/libpcap socket filters and seccomp; translated to eBPF inside the kernel |
| **Cilium** | CNCF graduated project providing Kubernetes networking, security and load balancing with an eBPF data path |
| **clsact** | Pseudo qdisc that provides the ingress and egress hooks used by tc BPF programs (`tc qdisc add dev X clsact`) |
| **CO-RE** (Compile Once – Run Everywhere) | libbpf mechanism that relocates field accesses at load time using BTF, so one compiled program runs on many kernel versions |
| **Constant blinding** | JIT hardening (`net.core.bpf_jit_harden`) that XORs immediate values with random keys to defeat JIT spraying |
| **Context** (`ctx`) | Pointer passed as the first argument of an eBPF program; its type depends on the program type (`struct xdp_md`, `struct __sk_buff`, `struct pt_regs`, …) |
| **Continuous profiling** | Always-on, low-frequency, fleet-wide stack sampling, stored for comparison over time (Parca, Pyroscope, OTel eBPF profiler) |
| **DEVMAP / CPUMAP** | Redirect maps: send XDP frames to another interface, or to another CPU that builds the skb |

## Glossary: D–E (5/14) {.dense .tight}

| Term | Definition |
|------|---------------|
| **Direct action** (`da`) | tc mode in which the return value of a BPF classifier is used directly as the action (`TC_ACT_OK`, `TC_ACT_SHOT`, …) |
| **Drop reason** | `enum skb_drop_reason` reported by the `skb:kfree_skb` tracepoint (kernel 5.17+) |
| **DSQ** | Dispatch queue in sched_ext: FIFO or vtime-ordered queue of runnable tasks; each CPU has a local DSQ |
| **DSR** | Direct Server Return: the backend replies directly to the client, bypassing the load balancer |
| **dynptr** | Verifier-tracked pointer with a runtime size, for variable-length data (ring buffer, skb, XDP) |
| **eBPF** (extended BPF) | Technology that safely runs small programs in the Linux kernel, without changing kernel source code or loading modules. Used to add run-time features to the kernel |
| **eBPF program** | Small piece of code compiled to BPF bytecode and run by the in-kernel virtual machine (or JIT-compiled), attached to events such as system calls, network packets or tracers |
| **eBPF sandbox** | The safe, restricted execution environment in the kernel that prevents eBPF programs from affecting system stability |
| **EDT** | Earliest Departure Time: pacing model where BPF stamps `skb->tstamp` and the fq qdisc sends at that time |
| **ELF section** (`SEC()`) | Section name in the BPF object file that tells libbpf the program type and attach point, e.g. `SEC("xdp")`, `SEC("tp/syscalls/sys_enter_execve")` |

## Glossary: E–H (6/14) {.dense .tight}

| Term | Definition |
|------|---------------|
| **Error injection** | Kernel functions marked `ALLOW_ERROR_INJECTION` whose return value `bpf_override_return()` may replace |
| **eunomia-bpf** | Toolchain (`ecc` compiler, `ecli` runner) that packages CO-RE eBPF programs with their metadata, optionally as WebAssembly modules |
| **Falco rule** | YAML detection rule made of a condition on event fields, an output template and a priority; built from lists and macros |
| **fentry / fexit** | BTF-based trampolines (5.5+) that attach to kernel function entry/exit with lower overhead than kprobes and typed arguments |
| **Flame graph** | Visualization of sampled stacks: width = share of samples, y = stack depth (Brendan Gregg) |
| **Folded stacks** | One line per unique stack, frames separated by `;`, followed by a count: input format of flame graph tools |
| **Gadget** | Inspektor Gadget unit: an eBPF tool packaged as an OCI image and enriched with container metadata |
| **Helper** | Numbered, stable-ABI kernel function callable from BPF (`bpf_map_lookup_elem`, …); the list is frozen at 211 |
| **Helper function** | Stable kernel function that eBPF programs may call (`bpf_map_lookup_elem`, `bpf_get_current_pid_tgid`, …); the set depends on the program type |
| **HID-BPF** | BPF programs that rewrite HID reports and report descriptors of input devices (6.3; struct_ops since 6.11) |

## Glossary: H–K (7/14) {.dense .tight}

| Term | Definition |
|------|---------------|
| **Hubble** | Observability layer of Cilium: flow logs, service maps and metrics from the eBPF data path |
| **ISA** (Instruction Set Architecture) | The eBPF instruction set: 64-bit, 11 registers (R0–R10), 512-byte stack; standardized by the IETF as RFC 9669 |
| **JIT (Just-In-Time) compiler** | Kernel compiler that translates eBPF bytecode into native machine code for faster execution (`net.core.bpf_jit_enable`) |
| **kallsyms** | `/proc/kallsyms`: kernel symbol table; JIT-compiled BPF programs appear there as `bpf_prog_<tag>_<name>` when `bpf_jit_kallsyms` is set |
| **kfunc** | Kernel function exposed to BPF through BTF (not a stable helper); declared with `__ksym` in the program, no ABI guarantee |
| **kprobe / kretprobe** | Dynamic instrumentation that runs a handler (or eBPF program) when a kernel function is called / returns |
| **kptr** | Kernel pointer stored in a map value, with ownership tracked by the verifier (`bpf_kptr_xchg()`) |
| **KRSI** | Kernel Runtime Security Instrumentation: the original name of the BPF LSM project |
| **KubeArmorPolicy** | KubeArmor resource restricting processes, files, network and capabilities of selected pods (`Allow`, `Audit`, `Block`) |
| **Kyanos** | eBPF-based network analysis tool that measures per-request latency (HTTP, Redis, MySQL) across the kernel stack |

## Glossary: L (8/14) {.dense .tight}

| Term | Definition |
|------|---------------|
| **Landlock** | Unprivileged, stackable LSM for self-sandboxing (file system access, TCP ports, scoping), Linux 5.13 |
| **libbpf** | Reference C library to load, manage and interact with eBPF programs (CO-RE relocations, skeletons, ring buffer, links) |
| **libbpf-tools** | CO-RE C ports of the BCC tools, in `bcc/libbpf-tools`, compiled once and run without LLVM on the target |
| **libxdp** | Library from the XDP project: multi-program dispatcher and AF_XDP `xsk` API, on top of libbpf |
| **Light skeleton** | Header generated by `bpftool gen skeleton -L`: loads programs through an in-kernel loader program, with no libbpf at run time |
| **LLVM / Clang** | Compiler infrastructure whose BPF back end (`clang --target=bpf`) compiles restricted C into eBPF bytecode; GCC has had a BPF back end since GCC 13 |
| **Local storage** | Map data attached to a kernel object (socket, task, inode, cgroup) and freed with it |
| **Lockdown** | LSM mode (`integrity`, `confidentiality`) that restricts BPF memory reads and user writes |
| **LSM** (Linux Security Modules) | Framework of security hooks in the kernel; **BPF LSM** (5.7+) lets eBPF programs implement MAC policies on these hooks |
| **lsm_cgroup** | BPF LSM programs attached to one cgroup (`BPF_LSM_CGROUP`, Linux 6.0); return 1 to allow, 0 to deny |

## Glossary: M–O (9/14) {.dense .tight}

| Term | Definition |
|------|---------------|
| **Maglev hashing** | Consistent hashing scheme from Google's Maglev LB, used by Katran and Cilium to pick backends |
| **Map** | Kernel key/value data structure (hash, array, LRU, ring buffer, …) shared between eBPF programs, or between the kernel and user space |
| **may_goto** | Instruction that bounds a loop with a runtime budget instead of a verifier proof (6.9+) |
| **may_goto / can_loop** | Instruction (6.9) giving loops a hidden run-time budget so the verifier can accept them |
| **memlock** | `RLIMIT_MEMLOCK` limit that capped BPF memory before Linux 5.11; since then BPF memory is charged to the memory cgroup |
| **min_core_btf** | `bpftool gen` subcommand that reduces a kernel BTF file to the types used by given BPF objects |
| **Netfilter** | Linux packet filtering framework (iptables, nftables) with five hooks: PREROUTING, INPUT, FORWARD, OUTPUT, POSTROUTING |
| **netkit** | BPF-programmable virtual device pair (6.7+) used as a faster replacement of veth for containers |
| **OBI** | OpenTelemetry eBPF Instrumentation: zero-code RED metrics and traces, donated by Grafana Labs (formerly Beyla) in 2025 |
| **Observability** | The ability to measure the internal behavior of the system in real time — with eBPF, for monitoring, debugging and security |

## Glossary: O–R (10/14) {.dense .tight}

| Term | Definition |
|------|---------------|
| **Off-CPU analysis** | Measuring where and why threads are blocked (I/O, locks, sleep) rather than where they run |
| **Open-coded iterator** | `bpf_iter_*_new/next/destroy` kfuncs looping inside one program (`bpf_for()`), 6.4+ |
| **OTLP profiles** | OpenTelemetry signal (experimental) for profiling data, emitted by the OpenTelemetry eBPF profiler |
| **Perf buffer** | Per-CPU buffers (`BPF_MAP_TYPE_PERF_EVENT_ARRAY`) to stream events to user space; superseded by the ring buffer for most uses |
| **Perf map** | `/tmp/perf-<PID>.map` file in which a JIT runtime publishes symbols of generated code for profilers |
| **Pinning** | Making a BPF object persistent by giving it a path in bpffs (`bpftool prog pin`, `bpf_obj_pin()`) |
| **PREVAIL** | Static eBPF verifier based on abstract interpretation, used by eBPF for Windows |
| **Program type** | Category of eBPF program (`BPF_PROG_TYPE_XDP`, `KPROBE`, `TRACEPOINT`, `SCHED_CLS`, `LSM`, …) that defines its context, helpers and attach points |
| **pwru** | Cilium tool that traces which kernel functions an `sk_buff` goes through |
| **Raw tracepoint** | Tracepoint access without argument conversion (`raw_tp`), faster; `tp_btf` adds BTF type information |

## Glossary: R–S (11/14) {.dense .tight}

| Term | Definition |
|------|---------------|
| **RED method** | Service-level methodology: Rate, Errors and Duration of requests |
| **Retis** | Red Hat packet tracing tool with packet tracking, netfilter, conntrack and OVS collectors |
| **retsnoop** | Kernel tracing tool that shows the call stack where an error code was produced |
| **RFC 9669** | IETF standard (2024) defining the BPF instruction set architecture |
| **Ring buffer** | `BPF_MAP_TYPE_RINGBUF` (5.8+): multi-producer, single-consumer buffer shared by all CPUs, with ordered events and reserve/commit API |
| **sched_ext** | Extensible scheduler class (Linux 6.12): CPU schedulers written in BPF, with automatic fallback to the fair class |
| **seccomp notify** | `SECCOMP_RET_USER_NOTIF` (5.0): a supervisor process decides on the system call through a file descriptor |
| **seccomp-bpf** | System call filtering mechanism that restricts what a process may do. It uses **classic BPF** (cBPF) filters, not eBPF |
| **Signed BPF programs** | Linux 6.18 support for verifying a signature at `BPF_PROG_LOAD`, through a signed loader program that checks the hash of the real program |
| **sk_buff** | Kernel structure that represents a network packet; BPF tc programs see a mirrored view, `struct __sk_buff` |

## Glossary: S–T (12/14) {.dense .tight}

| Term | Definition |
|------|---------------|
| **sk_lookup** | Program (kernel 5.9) that chooses the listening socket for an incoming connection, per network namespace |
| **Skeleton** | Header generated by `bpftool gen skeleton` that embeds a BPF object and exposes typed `open/load/attach/destroy` functions and its maps and globals |
| **Sleepable program** | BPF program allowed to call helpers that may sleep (`lsm.s/`, `fentry.s/`...), e.g. `bpf_ima_inode_hash()` |
| **Socket-level LB** | Service load balancing done at `connect()`/`sendmsg()` with cgroup `sock_addr` programs, instead of per-packet NAT |
| **sockmap / sockhash** | Maps holding sockets, used by `sk_msg`/`sk_skb` programs to redirect data between sockets |
| **sockops** | Cgroup program called at TCP events to tune connections, fill sockmaps or handle TCP header options |
| **Split BTF** | BTF of a kernel module, stored as a delta on top of the vmlinux BTF |
| **struct_ops** | Mechanism to implement a kernel ops table (TCP congestion control, sched_ext) in BPF |
| **Subskeleton** | Skeleton for a BPF library linked into a larger object (`bpftool gen subskeleton`) |
| **Tail call** | Jump from one eBPF program to another through a `BPF_MAP_TYPE_PROG_ARRAY` without returning (max 33 chained calls) |

## Glossary: T–U (13/14) {.dense .tight}

| Term | Definition |
|------|---------------|
| **tc** (traffic control) | Linux queueing and classification subsystem; BPF classifiers run on ingress/egress with `struct __sk_buff` context |
| **tcx** | Link-based tc attachment (6.6+) with multi-program ordering, no qdisc needed |
| **tracefs** | File system mounted on `/sys/kernel/tracing` that exposes ftrace, tracepoints, kprobe/uprobe events and `trace_pipe` |
| **Tracepoint** | Static, stable instrumentation point compiled into the kernel (`/sys/kernel/tracing/events`), usable as an eBPF attachment point |
| **TracingPolicy** | Tetragon custom resource that selects hooks, filters arguments in the kernel and defines actions (`Post`, `Sigkill`, `Override`...) |
| **uBPF** | User-space eBPF interpreter and JIT library (iovisor) |
| **UMEM** | User-space memory area of equal-sized frames shared by an AF_XDP socket and the kernel |
| **uprobe / uretprobe** | Dynamic instrumentation of user-space functions in executables and libraries, on entry / on return |
| **USDT** (User Statically Defined Tracing) | Static probes compiled into user-space applications (`sys/sdt.h`), described in ELF notes and attached as uprobes |
| **USDT semaphore** | Counter incremented by a tracer so that an application computes probe arguments only when someone is listening |

## Glossary: U–X (14/14) {.dense .tight}

| Term | Definition |
|------|---------------|
| **USE method** | Performance methodology: check Utilization, Saturation and Errors of every resource (Brendan Gregg) |
| **Verifier** | Kernel component that statically analyzes every program before loading, to prove memory safety and termination |
| **veristat** | Tool reporting verifier statistics (processed instructions, states) per program, and comparing two builds |
| **virtme-ng** | Tool that boots a kernel in QEMU/KVM in seconds using the host file system; used for multi-kernel tests |
| **vmlinux.h** | Header with all kernel types, generated from BTF by `bpftool btf dump file /sys/kernel/btf/vmlinux format c` |
| **XDP** (eXpress Data Path) | eBPF hook in the network driver, before `sk_buff` allocation, for very fast packet processing; actions `XDP_PASS`, `XDP_DROP`, `XDP_TX`, `XDP_REDIRECT`, `XDP_ABORTED` |
| **XDP dispatcher** | libxdp program that chains several XDP programs on one interface through `freplace` extensions |
| **XDP multi-buffer (frags)** | XDP support for frames larger than one page (kernel 5.18), programs declared with `SEC("xdp.frags")` |
| **xlated** | The eBPF instructions as rewritten by the verifier (`bpftool prog dump xlated`), as opposed to the JIT-compiled native code (`dump jited`) |
| **XSKMAP** | Map of AF_XDP sockets, target of `bpf_redirect_map()` from an XDP program |


# XXIV. Further Reading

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

## Links: toolchains and libraries (1/2) {.xdense}

- BPF portability and CO-RE (Andrii Nakryiko) — <https://nakryiko.com/posts/bpf-portability-and-co-re/>
- BCC to libbpf conversion guide — <https://nakryiko.com/posts/bcc-to-libbpf-howto-guide/>
- libbpf documentation — <https://docs.kernel.org/bpf/libbpf/index.html>
- libbpf program types and ELF section names — <https://docs.kernel.org/bpf/libbpf/program_types.html>
- libbpf-bootstrap — <https://github.com/libbpf/libbpf-bootstrap>
- vmlinux.h per architecture — <https://github.com/libbpf/vmlinux.h>
- BTF documentation — <https://docs.kernel.org/bpf/btf.html>
- BTFHub — <https://github.com/aquasecurity/btfhub>
- GCC eBPF options — <https://gcc.gnu.org/onlinedocs/gcc/eBPF-Options.html>
- ebpf-go (cilium/ebpf) documentation — <https://ebpf-go.dev>
- libbpfgo — <https://github.com/aquasecurity/libbpfgo>
- Aya book — <https://aya-rs.dev/book/>

## Links: toolchains and libraries (2/2) {.xdense}

- libbpf-rs — <https://github.com/libbpf/libbpf-rs>
- ply — <https://github.com/iovisor/ply>
- eunomia-bpf — <https://github.com/eunomia-bpf/eunomia-bpf>
- bpftime — <https://github.com/eunomia-bpf/bpftime>
- uBPF — <https://github.com/iovisor/ubpf>
- rbpf — <https://github.com/qmonnet/rbpf>
- PREVAIL verifier — <https://github.com/vbpf/ebpf-verifier>
- eBPF for Windows — <https://github.com/microsoft/ebpf-for-windows>

## Links: kernel reference {.xdense}

- Linux kernel BPF documentation — <https://docs.kernel.org/bpf/>
- BPF Instruction Set Architecture, RFC 9669 — <https://www.rfc-editor.org/rfc/rfc9669>
- libbpf program types and ELF sections — <https://docs.kernel.org/bpf/libbpf/program_types.html>
- BPF kfuncs — <https://docs.kernel.org/bpf/kfuncs.html>
- BPF maps — <https://docs.kernel.org/bpf/maps.html>
- BPF Features by Linux Kernel Version (iovisor/bcc) — <https://github.com/iovisor/bcc/blob/master/docs/kernel-versions.md>
- UAPI header include/uapi/linux/bpf.h (libbpf mirror) — <https://github.com/libbpf/libbpf/blob/master/include/uapi/linux/bpf.h>
- bpf-helpers(7) man page — <https://man7.org/linux/man-pages/man7/bpf-helpers.7.html>
- eBPF Docs: program types, map types, helpers, kfuncs — <https://docs.ebpf.io/>

## Links: networking (1/2) {.xdense}

- XDP project: xdp-tools (libxdp, xdp-loader, xdpdump, xdp-filter, xdp-bench) — <https://github.com/xdp-project/xdp-tools>
- XDP tutorial — <https://github.com/xdp-project/xdp-tutorial>
- Kernel docs: AF_XDP — <https://docs.kernel.org/networking/af_xdp.html>
- Høiland-Jørgensen et al., "The eXpress Data Path", CoNEXT 2018 — <https://dl.acm.org/doi/10.1145/3281411.3281443>
- Cilium documentation — <https://docs.cilium.io>
- Cilium BPF and XDP Reference Guide — <https://docs.cilium.io/en/stable/reference-guides/bpf/>
- Hubble — <https://github.com/cilium/hubble>
- Calico eBPF data plane — <https://docs.tigera.io/calico/latest/operations/ebpf/>
- Katran — <https://github.com/facebookincubator/katran>
- Meta engineering, "Open-sourcing Katran" (2018) — <https://engineering.fb.com/2018/05/22/open-source/open-sourcing-katran-a-scalable-network-load-balancer/>
- Cloudflare, "L4Drop: XDP DDoS Mitigations" — <https://blog.cloudflare.com/l4drop-xdp-ebpf-based-ddos-mitigations/>
- Cloudflare, "Unimog - Cloudflare's edge load balancer" — <https://blog.cloudflare.com/unimog-cloudflares-edge-load-balancer/>

## Links: networking (2/2) {.xdense}

- Cloudflare ebpf_exporter — <https://github.com/cloudflare/ebpf_exporter>
- LoxiLB — <https://github.com/loxilb-io/loxilb>
- Merbridge — <https://github.com/merbridge/merbridge>
- pwru — <https://github.com/cilium/pwru>
- Retis — <https://retis.readthedocs.io>
- ipftrace2 — <https://github.com/YutaroHayakawa/ipftrace2>
- Kernel BPF selftests (bpf_dctcp, bpf_cubic, test_sk_lookup, tcp_hdr_options) — <https://git.kernel.org/pub/scm/linux/kernel/git/bpf/bpf-next.git/tree/tools/testing/selftests/bpf/progs>

## Links: observability and profiling (1/3) {.xdense}

- BCC tools and libbpf-tools — <https://github.com/iovisor/bcc>
- bpftrace — <https://github.com/bpftrace/bpftrace>
- Brendan Gregg, Linux eBPF tracing tools — <https://www.brendangregg.com/ebpf.html>
- Brendan Gregg, The USE Method — <https://www.brendangregg.com/usemethod.html>
- FlameGraph — <https://github.com/brendangregg/FlameGraph>
- Speedscope — <https://www.speedscope.app>
- Linux uprobe tracer documentation — <https://docs.kernel.org/trace/uprobetracer.html>
- Parca — <https://www.parca.dev>
- Parca agent — <https://github.com/parca-dev/parca-agent>
- Grafana Pyroscope — <https://github.com/grafana/pyroscope>
- OpenTelemetry eBPF profiler — <https://github.com/open-telemetry/opentelemetry-ebpf-profiler>
- OpenTelemetry eBPF Instrumentation (OBI) — <https://github.com/open-telemetry/opentelemetry-ebpf-instrumentation>

## Links: observability and profiling (2/3) {.xdense}

- Grafana Beyla — <https://github.com/grafana/beyla>
- Grafana, "Why we donated Beyla to OpenTelemetry" — <https://grafana.com/blog/2025/05/07/opentelemetry-ebpf-instrumentation-beyla-donation/>
- OpenTelemetry Go auto-instrumentation — <https://github.com/open-telemetry/opentelemetry-go-instrumentation>
- Odigos — <https://github.com/odigos-io/odigos>
- Pixie — <https://px.dev>
- Coroot — <https://coroot.com>
- DeepFlow — <https://deepflow.io>
- Caretta — <https://github.com/groundcover-com/caretta>
- Cloudflare ebpf_exporter — <https://github.com/cloudflare/ebpf_exporter>
- Netdata — <https://github.com/netdata/netdata>
- Kepler — <https://github.com/sustainable-computing-io/kepler>
- Inspektor Gadget — <https://inspektor-gadget.io>

## Links: observability and profiling (3/3) {.xdense}

- kubectl-trace — <https://github.com/iovisor/kubectl-trace>
- bpftop (Netflix) — <https://github.com/Netflix/bpftop>

## Links: security (1/2) {.xdense}

- Kernel documentation: LSM BPF programs — <https://docs.kernel.org/bpf/prog_lsm.html>
- Kernel documentation: BPF signing — <https://docs.kernel.org/bpf/signing.html>
- Kernel documentation: Landlock — <https://docs.kernel.org/userspace-api/landlock.html>
- Kernel documentation: seccomp BPF — <https://docs.kernel.org/userspace-api/seccomp_filter.html>
- Falco — <https://falco.org/docs/>
- Falco source — <https://github.com/falcosecurity/falco>
- Tetragon — <https://tetragon.io/docs/>
- Tetragon source — <https://github.com/cilium/tetragon>
- Tracee — <https://aquasecurity.github.io/tracee/>
- Tracee source — <https://github.com/aquasecurity/tracee>
- KubeArmor — <https://docs.kubearmor.io/>
- KubeArmor source — <https://github.com/kubearmor/KubeArmor>

## Links: security (2/2) {.xdense}

- Pulsar — <https://github.com/exein-io/pulsar>
- Pulsar rules — <https://docs.exein.io/pulsar/concepts/rules>
- Sysmon for Linux — <https://github.com/microsoft/SysmonForLinux>
- bpflock — <https://github.com/linux-lock/bpflock>
- libseccomp — <https://github.com/seccomp/libseccomp>
- Kubernetes Pod Security Standards — <https://kubernetes.io/docs/concepts/security/pod-security-standards/>
- eBPF Foundation (security assessments) — <https://ebpf.foundation/>

## Links: extensibility, testing and operations (1/2) {.xdense}

- sched_ext kernel documentation — <https://docs.kernel.org/scheduler/sched-ext.html>
- sched-ext/scx schedulers and tools — <https://github.com/sched-ext/scx>
- HID-BPF kernel documentation — <https://docs.kernel.org/hid/hid-bpf.html>
- udev-hid-bpf — <https://gitlab.freedesktop.org/libevdev/udev-hid-bpf>
- BPF iterators — <https://docs.kernel.org/bpf/bpf_iterators.html>
- BPF kfuncs — <https://docs.kernel.org/bpf/kfuncs.html>
- bpftune — <https://github.com/oracle/bpftune>
- veristat — <https://github.com/libbpf/veristat>
- virtme-ng — <https://github.com/arighi/virtme-ng>
- vmtest — <https://github.com/danobi/vmtest>
- libbpf CI — <https://github.com/libbpf/ci>
- retsnoop — <https://github.com/anakryiko/retsnoop>

## Links: extensibility, testing and operations (2/2) {.xdense}

- BTFHub — <https://github.com/aquasecurity/btfhub>
- bpfman — <https://bpfman.io>
- xdp-tools (libxdp, xdp-loader) — <https://github.com/xdp-project/xdp-tools>
- bpftop — <https://github.com/Netflix/bpftop>
- RFC 9669, BPF Instruction Set Architecture — <https://www.rfc-editor.org/rfc/rfc9669>
- eBPF for Windows — <https://github.com/microsoft/ebpf-for-windows>
- uBPF — <https://github.com/iovisor/ubpf>
- bpftime — <https://github.com/eunomia-bpf/bpftime>
- PREVAIL verifier — <https://github.com/vbpf/ebpf-verifier>
- libbpf-bootstrap — <https://github.com/libbpf/libbpf-bootstrap>
- docs.ebpf.io — <https://docs.ebpf.io>

# XXV. Bibliography

## How to use this bibliography

- References are grouped by kind: **foundational papers**, **research** (verification, security, systems), **specifications and reference documentation**, **books**, **reports and audits**, **talks and slides**
- Numbers in brackets are stable: cite them in notes as `[B12]`
- Online documentation changes with every kernel release: always check the version matching **your** kernel (`uname -r`) and libbpf (`pkg-config --modversion libbpf`)
- Documents marked † are in the local library of the session (`references/library/documentation/`, not versioned — see `references/README.md`)

::: tip
Start with [B30] (book) and [B20] (kernel documentation), then read the papers of the topic you work on.
:::

## Foundational papers {.dense}

| # | Reference |
|--|------------------------|
| **B1** | S. McCanne, V. Jacobson. "The BSD Packet Filter: A New Architecture for User-level Packet Capture." *Proceedings of the USENIX Winter 1993 Conference*, San Diego, 1993 — the original (classic) BPF |
| **B2** | T. Høiland-Jørgensen, J. D. Brouer, D. Borkmann, J. Fastabend, T. Herbert, D. Ahern, D. Miller. "The eXpress Data Path: Fast Programmable Packet Processing in the Operating System Kernel." *ACM CoNEXT 2018* — the reference paper on XDP |
| **B3** | M. A. M. Vieira, M. S. Castanho, R. D. G. Pacífico, E. R. S. Santos, E. P. M. Câmara Júnior, L. F. M. Vieira. "Fast Packet Processing with eBPF and XDP: Concepts, Code, Challenges, and Applications." *ACM Computing Surveys* 53(1), 2020 |
| **B4** | D. Scholz, D. Raumer, P. Emmerich, A. Kurtz, K. Lesiak, G. Carle. "Performance Implications of Packet Filtering with Linux eBPF." *30th International Teletraffic Congress (ITC 30)*, 2018 † |
| **B5** | S. Sabella, L. Deri. "Using eBPF for network traffic analysis." ntop † |

## Research: verification of the verifier and the JIT {.dense}

| # | Reference |
|--|------------------------|
| **B6** | E. Gershuni, N. Amit, A. Gurfinkel, N. Narodytska, J. A. Navas, N. Rinetzky, L. Ryzhyk, M. Sagiv. "Simple and Precise Static Analysis of Untrusted Linux Kernel Extensions." *PLDI 2019* — the PREVAIL verifier (also used by eBPF for Windows) |
| **B7** | L. Nelson, J. Van Geffen, E. Torlak, X. Wang. "Specification and verification in the field: Applying formal methods to BPF just-in-time compilers in the Linux kernel." *OSDI 2020* — Jitterbug |
| **B8** | H. Vishwanathan, M. Shachnai, S. Narayana, S. Nagarakatte. "Sound, Precise, and Fast Abstract Interpretation with Tristate Numbers." *CGO 2022* — tnums, the verifier's bit-level abstract domain |
| **B9** | S. Bhat, H. Shacham. "Formal Verification of the Linux Kernel eBPF Verifier Range Analysis." The University of Texas at Austin, May 2022 † |

## Research: security and systems {.dense}

| # | Reference |
|--|------------------------|
| **B10** | Y. He, R. Guo, Y. Xing, X. Che, K. Sun, Z. Liu, K. Xu, Q. Li. "Cross Container Attacks: The Bewildered eBPF on Clouds." *32nd USENIX Security Symposium*, 2023 — why tracing capabilities must not be granted to containers † |
| **B11** | J. Jia, Y. Zhu, D. Williams, A. Arcangeli, C. Canella, H. Franke, T. Feldman-Fitzthum, D. Skarlatos, D. Gruss, T. Xu. "Programmable System Call Security with eBPF." arXiv:2302.10366, 2023 † |
| **B12** | Y. Zhong et al. "XRP: In-Kernel Storage Functions with eBPF." *OSDI 2022* — eBPF in the NVMe storage path |
| **B13** | A. Osaki, M. Poisson, S. Makino, R. Shiiba et al. "Dynamic Fixed-point Values in eBPF: a Case for Fully In-kernel Anomaly Detection." *AINTEC '24*, ACM, 2024 † |

## Specifications and reference documentation (1/2) {.dense}

| # | Reference |
|--|------------------------|
| **B20** | Linux kernel documentation, "BPF Documentation" — verifier, maps, helpers, kfuncs, BTF, libbpf, standardization: <https://docs.kernel.org/bpf/> |
| **B21** | D. Thaler (Ed.). **RFC 9669**, "BPF Instruction Set Architecture (ISA)." IETF, October 2024: <https://www.rfc-editor.org/rfc/rfc9669> |
| **B22** | Linux kernel documentation, "Program Types and ELF Sections": <https://docs.kernel.org/bpf/libbpf/program_types.html> † |
| **B23** | Manual pages: `bpf(2)`, `bpf-helpers(7)`, `tc-bpf(8)`, `bpftool(8)` and `bpftool-prog(8)`, `bpftool-map(8)`, `bpftool-gen(8)`, … |
| **B24** | libbpf API documentation: <https://libbpf.readthedocs.io/> |
## Specifications and reference documentation (2/2) {.dense}

| # | Reference |
|--|------------------------|
| **B25** | eBPF Docs (community reference of program types, maps, helpers, kfuncs): <https://docs.ebpf.io/> |
| **B26** | Cilium, "BPF and XDP Reference Guide": <https://docs.cilium.io/en/stable/reference-guides/bpf/> |
| **B27** | BCC, "BPF Features by Linux Kernel Version": <https://github.com/iovisor/bcc/blob/master/docs/kernel-versions.md> |
| **B28** | bpftrace reference guide: <https://github.com/bpftrace/bpftrace/tree/master/man/adoc> |

## Books {.dense}

| # | Reference |
|--|------------------------|
| **B30** | L. Rice. *Learning eBPF: Programming the Linux Kernel for Enhanced Observability, Networking, and Security*. O'Reilly, 2023 (free PDF from Isovalent) † |
| **B31** | B. Gregg. *BPF Performance Tools: Linux System and Application Observability*. Addison-Wesley, 2019 |
| **B32** | B. Gregg. *Systems Performance: Enterprise and the Cloud*, 2nd edition. Addison-Wesley, 2020 |
| **B33** | D. Calavera, L. Fontana. *Linux Observability with BPF*. O'Reilly, 2019 |
| **B34** | N. R. Ivánkó, J. Salazar. *Security Observability with eBPF*. O'Reilly report, 2022 |
| **B35** | L. Rice. *What Is eBPF?* O'Reilly report, 2022 † |
| **B36** | *Buzzing Across Space: The Illustrated Children's Guide to eBPF* — a gentle introduction for non-specialists † |
| **B37** | M. Kehoe. *Learning eBPF: High performance observability, networking, and security programming on Linux* — a different work from [B30] † |

## Reports and audits {.dense}

| # | Reference |
|--|------------------------|
| **B40** | C. Anley, N. Theis. *eBPF Verifier Code Review*. NCC Group, prepared for the eBPF Foundation, version 1.0, November 11, 2024 † |
| **B41** | J. Kelly, J. Callaghan, A. Martin. *eBPF Security Threat Model*. ControlPlane (control-plane.io) † |
| **B42** | *The State of eBPF*. Industry report, January 2024 † |

## Talks and slides {.dense}

| # | Reference |
|--|------------------------|
| **B50** | Q. Monnet. "Introduction to eBPF (for network packet processing)." FRnOG 28, Paris, March 24, 2017 † |
| **B51** | D. Beckett, J. Kicinski (Netronome). "eBPF/XDP." Tutorial, ACM SIGCOMM 2018 † |
| **B52** | J. D. Brouer (Red Hat). "Introduction to: XDP and BPF building blocks." ebplane, Sunnyvale, October 2019 † |
| **B53** | B. Gregg. "Performance Analysis Superpowers with Linux eBPF." Velocity, June 2017 † |
| **B54** | D. Thompson, L. Yan (Linaro). "Kernel analysis using eBPF." † |
| **B55** | M. Kehoe. "eBPF: The next power tool of SREs." SREcon22 Americas, 2022 † |
| **B56** | L. Rice (Isovalent at Cisco). "Introduction to eBPF! Superpowers for Linux." Cisco Live, BRKSEC-2169 † |
| **B57** | P. Collado Soto. "TCP Introspection with eBPF." July 1, 2025 † |
| **B58** | A. Maestretti, B. Gregg (Netflix). "Security Monitoring with eBPF." BSides San Francisco, 2017 † |

## License

This work is licensed under a **Creative Commons Attribution-ShareAlike 3.0 Unported License** (CC BY-SA 3.0): <https://creativecommons.org/licenses/by-sa/3.0/>.

It makes use of the works of **Mateus Machado Luna**.

Third-party figures (Brendan Gregg, Kyanos, Cilium documentation, Dan Nanni, and others) remain the property of their authors and are credited on each slide.

## Questions? {.shot}

::: center
**Questions?**

Thierry GAYET — LinuX Maine association — <https://linuxmaine.org/>
:::
