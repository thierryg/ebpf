# References

Third-party material collected while preparing the session. It is **not
versioned** in this repository: the documents keep their authors' licenses.
Copy them locally into `references/library/` (ignored by Git) if needed.

## Upstream repositories used for the labs and the slides

| Project | Upstream | License | Used for |
|---|---|---|---|
| bpf-developer-tutorial | <https://github.com/eunomia-bpf/bpf-developer-tutorial> | MIT | Walkthrough examples of section IX (helloworld, opensnoop, bootstrap, memleak, lsm-connect, tc, xdp) |
| eunomia-bpf (`ecc`, `ecli`) | <https://github.com/eunomia-bpf/eunomia-bpf> | MIT | Compile and run the tutorial examples |
| Learning eBPF (book code) | <https://github.com/lizrice/learning-ebpf> | Apache-2.0 | Book companion code (Liz Rice, O'Reilly, 2023) |
| The Beginner's Guide to eBPF | <https://github.com/lizrice/ebpf-beginners> | Apache-2.0 | BCC and Python examples |
| eBPF-Guide | <https://github.com/mikeroyal/eBPF-Guide> | see upstream | Curated list of eBPF resources |
| bpftool | <https://github.com/libbpf/bpftool> | GPL-2.0 / BSD-2-Clause | `labs/tools/build-bpftool.sh upstream` |
| libbpf | <https://github.com/libbpf/libbpf> | LGPL-2.1 / BSD-2-Clause | Labs 07 and 08 |
| Kyanos | <https://github.com/hengyoush/kyanos> | see upstream | `labs/10-kyanos`, section XVI |
| simple filter (Capitole du Libre 2024) | talk "Modify your kernel at runtime with eBPF!" | GPL-3.0 | `labs/08-xdp-drop-icmp`, slides "a simple example" |
| intro-ebpf-with-go | Go module `go.sazak.io/intro-ebpf` | see upstream | Go (cilium/ebpf) hello world, readline uprobe, packet counter |
| Fast Packet Processing with eBPF and XDP | companion code of the ACM Computing Surveys paper | see upstream | XDP examples |
| EECS6891 eBPF Tutorial | Columbia University eBPF seminar | see upstream | hello world, syscount, XDP, access control |

To get them back:

```sh
mkdir -p references/library/labs && cd references/library/labs
git clone https://github.com/eunomia-bpf/bpf-developer-tutorial
git clone https://github.com/lizrice/learning-ebpf
git clone https://github.com/lizrice/ebpf-beginners
```

## Kernel sources for bpftool

The original session rebuilt `bpftool` from the Ubuntu `linux-oem-6.14`
source package (6.14.0-1014.14) — a 1.9 GB tree. It is not kept: run
`labs/tools/build-bpftool.sh ubuntu-kernel` to fetch the sources of the
running kernel, or `labs/tools/build-bpftool.sh upstream` (recommended).

## Document library (local only)

Papers, talks and reports used to prepare the slides (`references/library/documentation/`):

| File | Topic |
|---|---|
| `Learning-eBPF - Full book.pdf` | Liz Rice, *Learning eBPF*, O'Reilly, 2023 |
| `Ebook What is eBPF OReilly report.pdf` | Liz Rice, *What Is eBPF?*, O'Reilly report |
| `LIz_Rice-Beginners_guide_to_eBPF.pdf` | Liz Rice, beginner's guide (talk) |
| `buzzing-across-space-illustrated-childrens-guide-to-ebpf.pdf` | Illustrated introduction to eBPF |
| `The_State_of_eBPF.pdf` | Industry report on eBPF adoption |
| `ebpf-standarization.pdf` | eBPF standardization (IETF BPF working group) |
| `Program Types and ELF Sections — The Linux Kernel documentation.pdf` | Kernel documentation: program types and ELF section names |
| `ebpf-verifier-range-analysis22.pdf` | Verifier range analysis (paper) |
| `usenixsecurity23-he.pdf`, `final_acm_paper.pdf`, `2302.10366v1.pdf`, `paper_1.2.pdf`, `Sabella.pdf` | Research papers (security, verification, packet processing) |
| `ControlPlane — eBPF Security Threat Model.pdf` | eBPF security threat model (ControlPlane) |
| `ncc_group_nccgroup_e015561_report_2024-11-11_v10.pdf` | NCC Group security assessment report |
| `BSidesSF2017_BPF_security_monitoring.pdf`, `BRKSEC-2169.pdf` | Security monitoring with BPF (talks) |
| `Velocity2017_BPF_superpowers.pdf`, `sre22amer_slides_kehoe_ebpf.pdf`, `learning-ebpf-michael-kehoe.pdf` | Performance and SRE talks (Brendan Gregg, Michael Kehoe) |
| `Kernel-Analysis-Using-eBPF-Daniel-Thompson-Linaro.pdf` | Kernel analysis with eBPF (Linaro) |
| `xdp-bpf-building-blocks.pdf`, `ITC30-Packet-Filtering-eBPF-XDP.pdf`, `FRnOG_28-3.pdf`, `eBPF TCP Info.pdf` | XDP and networking |
| `lothore-ebpf-howto.pdf` | "Modify your kernel at runtime with eBPF!" (Capitole du Libre 2024) |
| `BreizhCamp 2023 eBPF.pdf`, `211201-slides-baptiste-jonglez.pdf`, `2021-EBPF.pdf`, `eBPF.pdf`, `eBPF-background.pdf`, `document.pdf` | Conference talks and course notes (French and English) |
| `EECS6891 - eBPF Tutorial.pdf` | Columbia EECS6891 tutorial slides |
| `ebpf-slide/` | Collection of eBPF slides grouped by topic (basic, advanced, networking, observability, security, Android) |
