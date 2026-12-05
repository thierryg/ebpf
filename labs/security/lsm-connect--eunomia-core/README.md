# lsm-connect (eunomia)

block outbound connections to a target IP with a BPF LSM program.

**Toolchain:** eunomia-bpf (`ecc` + `ecli`). See `../../toolchains/eunomia/`.

```sh
ecc lsm-connect.bpf.c 
sudo ecli run package.json
```

_Source: eunomia-bpf — examples/bpftools/lsm-connect. License: MIT._

---

---
layout: post
title: lsm-connect
date: 2022-10-10 16:18
category: bpftools
author: yunwei37
tags: [bpftools, examples, lsm, no-output]
summary: BPF LSM program (on socket_connect hook) that prevents any connection towards 1.1.1.1 to happen. Found in demo-cloud-native-ebpf-day
---


## run

```console
# for x86_64 and aarch64
docker run -it -v `pwd`/:/src/ ghcr.io/eunomia-bpf/ecc-`uname -m`:latest
```

or compile with `ecc`:

```console
$ ecc lsm-connect.bpf.c
Compiling bpf object...
Packing ebpf object and config into package.json...
```

Run:

```console
sudo ecli run examples/bpftools/lsm-connect/package.json
```

## reference

<https://github.com/leodido/demo-cloud-native-ebpf-day>
