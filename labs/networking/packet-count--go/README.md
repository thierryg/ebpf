# Per-protocol packet counter (Go + cilium/ebpf)

an XDP program counting packets, served as live metrics by a Go HTTP server.

**Toolchain:** Go + `cilium/ebpf` (`bpf2go`) and clang for the `.c` program. Requires a Go toolchain and clang/LLVM.

```sh
go generate   # runs bpf2go: compiles the .c program and generates the ebpf_bpf*.go loaders
go build      # builds the userspace binary
sudo ./<binary>
```

_Note: upstream is a single Go module covering all three examples; `go.mod`/`go.sum` are copied here so the example is self-contained._

_Source: intro-ebpf-with-go — 0x03-packet-count. License: see upstream._
