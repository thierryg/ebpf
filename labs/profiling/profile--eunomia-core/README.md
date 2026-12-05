# profile (eunomia)

sampling CPU profiler using perf events and stack traces.

**Toolchain:** eunomia-bpf (`ecc` + `ecli`). See `../../toolchains/eunomia/`.

```sh
ecc profile.bpf.c profile.h
sudo ecli run package.json
```

_Source: eunomia-bpf — examples/bpftools/profile. License: MIT._
