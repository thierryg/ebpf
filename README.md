# eBPF on GNU/Linux

Training material from the LinuX Maine session of November 22, 2025 (Le Mans),
**translated into US technical English** and reviewed: a slide deck written in
Markdown, a script that builds it into a 16:9 PDF, and a set of small, clean
lab examples that compile against libbpf.

Recording of the original (French) session: <https://www.youtube.com/watch?v=t9GhBulGNXI>

## Contents

| Path | What it is |
|---|---|
| `slides/ebpf-linux-slides.md` | **Source** of the deck (pandoc Markdown, ~600 slides) |
| `slides/ebpf-linux-slides.pdf` | Built deck (16:9) |
| `slides/build-slides.sh` | Markdown → HTML → PDF build script (pandoc + Chrome or WeasyPrint) |
| `slides/theme.css` | Slide layout and styles |
| `slides/diagrams/*.dot` | Graphviz diagrams, rendered to SVG at build time |
| `slides/images/` | Figures (translated to English or credited third-party figures) |
| `labs/` | An **eBPF examples SDK**: ~100 examples organized by theme (tracing, networking, security, profiling, scheduling, maps, advanced, bpftrace), across libbpf, eunomia-bpf, BCC, bpftrace, Go and Rust — see [`labs/README.md`](labs/README.md) and [`labs/GETTING-STARTED.md`](labs/GETTING-STARTED.md) |
| `references/` | Upstream projects, papers and talks used to prepare the session — see [`references/README.md`](references/README.md) |
| `fr/ebpf-linux-slides.fr.pdf` | The original French deck, kept for reference |

## Outline

The deck (~600 slides) is meant as a **technical reference** on eBPF under Linux:
sections I–XVI follow the original training session, sections XVII–XXII cover
the whole tool ecosystem, and the last three sections are reference material.

| # | Section | # | Section |
|---|---|---|---|
| I | Introduction — BPF, cBPF and eBPF, history, ecosystem | XIV | libbpf — API and data structures |
| II | Use cases | XV | Debugging |
| III | Netfilter hooks — the Linux network stack | XVI | Tools: Kyanos |
| IV | Kprobes and uprobes | XVII | Development toolchains and libraries — clang/GCC, BTF, CO-RE, libbpf-bootstrap, cilium/ebpf, libbpfgo, Aya, libbpf-rs, eunomia-bpf, user-space runtimes |
| V | eBPF architecture — ISA, program types, verifier, maps, helpers, security | XVIII | Kernel reference — `bpf()` commands, program types, `SEC()` names, map types, helpers, kfuncs, ISA, verifier limits and errors, feature matrix, privileges, sysctls, Kconfig |
| VI | Why eBPF? | XIX | The networking ecosystem — XDP, AF_XDP, libxdp/xdp-tools, tc/tcx/netkit, Cilium/Hubble, Calico, Katran, LoxiLB, sockops/sk_msg, pwru, Retis |
| VII | Life of a packet in eBPF (Cilium datapath) | XX | Observability, tracing and profiling — BCC and libbpf-tools catalogs, bpftrace cheat sheets, USDT, continuous profilers, eBPF APM (OBI/Beyla, Pixie, Coroot…), exporters, Inspektor Gadget |
| VIII | eBPF maps | XXI | Security — BPF LSM, seccomp, Landlock, Falco, Tetragon, Tracee, KubeArmor, systemd, threat model, auditing, hardening |
| IX | Hands-on labs | XXII | Kernel extensibility, testing and operations — struct_ops, sched_ext, HID-BPF, iterators, modern BPF, test runs, veristat, virtme-ng, packaging, bpfman, Kubernetes, tool selection guide, learning path |
| X | BCC | XXIII | **Glossary** — 140 terms, A to Z |
| XI | bpftrace | XXIV | Further reading — diagrams and links by topic |
| XII | bpftool | XXV | **Bibliography** — papers, specifications, books, reports, talks |
| XIII | iproute2 | | |

## Building the slides

Requirements: `pandoc` (≥ 2.9), `graphviz`, `fonts-dejavu`, and Google
Chrome/Chromium (or WeasyPrint).

```sh
sudo apt install pandoc graphviz fonts-dejavu chromium   # Debian/Ubuntu
make slides            # -> slides/ebpf-linux-slides.pdf
```

The build reports every slide whose content does not fit the page
(`FAIL_ON_OVERFLOW=1 make slides` turns that into an error). Slide syntax
(`## Title {.dense}`, `::: columns`, `::: tip`, …) is documented at the top of
`slides/build-slides.sh`.

## Building the labs

```sh
sudo apt install clang llvm libbpf-dev libelf-dev zlib1g-dev pkg-config \
                 linux-tools-$(uname -r)                         # Ubuntu
make labs              # compiles every lab; no root needed
labs/tools/check-env.sh   # kernel configuration and tool check
```

Loading programs needs root (or `CAP_BPF` + `CAP_NET_ADMIN`/`CAP_PERFMON`):
each lab's README gives the `make load` / `make unload` commands. Run them in a
VM or on a test machine.

## What changed from the original

- Full translation into US technical English, including the figures that
  contained French text (rebuilt as Markdown tables or Graphviz diagrams).
- Code that was shown as screenshots is now text, copied from upstream when it
  comes from a third-party tutorial.
- Factual corrections, among others: kernel versions in the timeline (`bpf()`
  in 3.18, kprobes in 4.1, XDP in 4.8, BPF LSM in 5.7, tcx in 6.6, netkit in
  6.7), the cBPF instruction limit (4096), x86-64 kprobe registers and current
  kernel symbols (`kernel_clone`, `do_sys_openat2`, `__x64_sys_*`), tracefs at
  `/sys/kernel/tracing`, `bpftool … autoattach`, the real libbpf `*_opts`
  fields and `LIBBPF_OPTS`, `sudo ulimit` (a shell builtin), seccomp-bpf being
  classic BPF, bpfilter removed from mainline, updated links.
- Sections XVII–XXV are new: a description of the tools around eBPF, kernel
  reference tables, a glossary and a bibliography. Facts were checked against
  the kernel/libbpf headers, the tools' `--help` and upstream documentation;
  version numbers that could not be confirmed are worded cautiously.
- The cloned third-party repositories and the kernel source tree used during the
  session are not copied: they are referenced in `references/README.md`, and the
  labs are new, minimal examples written for this repository.

## Licenses and credits

- Slides: Creative Commons Attribution-ShareAlike 3.0 (CC BY-SA 3.0), as the
  original deck. Author: Thierry GAYET — LinuX Maine association
  (<https://linuxmaine.org/>). Third-party figures are credited on each slide
  (ebpf.io, Cilium documentation, Brendan Gregg, Jan Engelhardt, Kyanos, …).
- Labs: the **curated** examples (marked ★) are GPL-2.0 (SPDX headers), except
  the XDP ICMP filter, derived from GPL-3.0 code. The many upstream examples
  keep their own licenses (MIT, Apache-2.0, GPL, …), copied into each example
  directory; see `labs/README.md` for the per-source license map.
- Examples walked through in section IX are quoted from
  [eunomia-bpf/bpf-developer-tutorial](https://github.com/eunomia-bpf/bpf-developer-tutorial) (MIT).
