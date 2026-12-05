# eBPF on GNU/Linux

Training material from the LinuX Maine session of November 22, 2025 (Le Mans),
**translated into US technical English** and reviewed: a slide deck written in
Markdown, a script that builds it into a 16:9 PDF, and a set of small, clean
lab examples that compile against libbpf.

Recording of the original (French) session: <https://www.youtube.com/watch?v=t9GhBulGNXI>

## Contents

| Path | What it is |
|---|---|
| `slides/ebpf-linux-slides.md` | **Source** of the deck (pandoc Markdown, ~300 slides) |
| `slides/ebpf-linux-slides.pdf` | Built deck (16:9) |
| `slides/build-slides.sh` | Markdown → HTML → PDF build script (pandoc + Chrome or WeasyPrint) |
| `slides/theme.css` | Slide layout and styles |
| `slides/diagrams/*.dot` | Graphviz diagrams, rendered to SVG at build time |
| `slides/images/` | Figures (translated to English or credited third-party figures) |
| `labs/` | Ten self-contained labs: XDP, tracepoints, kprobes, uprobes, bpftrace, BCC, libbpf + ring buffer, tc — see [`labs/README.md`](labs/README.md) |
| `references/` | Upstream projects, papers and talks used to prepare the session — see [`references/README.md`](references/README.md) |
| `fr/ebpf-linux-slides.fr.pdf` | The original French deck, kept for reference |

## Outline

1. Introduction — BPF, cBPF and eBPF, history, ecosystem
2. Use cases — who uses eBPF
3. Netfilter hooks — the Linux network stack
4. Kprobes and uprobes — dynamic instrumentation through tracefs
5. eBPF architecture — ISA, program types, verifier, maps, helpers, loading, security
6. Why eBPF?
7. Life of a packet in eBPF (Cilium datapath)
8. eBPF maps — limits and connection tracking
9. Hands-on labs — eunomia-bpf tutorial walkthrough and the labs of this repository
10. BCC
11. bpftrace
12. bpftool — including building it from source
13. iproute2 — loading XDP and tc programs with `ip` and `tc`
14. libbpf — API, data structures, skeletons
15. Debugging
16. Tools: Kyanos
17. Glossary
18. Further reading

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
- The cloned third-party repositories and the kernel source tree used during the
  session are not copied: they are referenced in `references/README.md`, and the
  labs are new, minimal examples written for this repository.

## Licenses and credits

- Slides: Creative Commons Attribution-ShareAlike 3.0 (CC BY-SA 3.0), as the
  original deck. Author: Thierry GAYET — LinuX Maine association
  (<https://linuxmaine.org/>). Third-party figures are credited on each slide
  (ebpf.io, Cilium documentation, Brendan Gregg, Jan Engelhardt, Kyanos, …).
- Labs: GPL-2.0 (SPDX headers in each file), except `labs/08-xdp-drop-icmp`,
  derived from GPL-3.0 code (see its `LICENSE` and README).
- Examples walked through in section IX are quoted from
  [eunomia-bpf/bpf-developer-tutorial](https://github.com/eunomia-bpf/bpf-developer-tutorial) (MIT).
