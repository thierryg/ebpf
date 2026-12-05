# Trace bash readline (Go + cilium/ebpf)

a uprobe on bash readline, read from a Go userspace program.

**Toolchain:** Go + `cilium/ebpf` (`bpf2go`) and clang for the `.c` program. Requires a Go toolchain and clang/LLVM.

```sh
go generate   # runs bpf2go: compiles the .c program and generates the ebpf_bpf*.go loaders
go build      # builds the userspace binary
sudo ./<binary>
```

_Note: upstream is a single Go module covering all three examples; `go.mod`/`go.sum` are copied here so the example is self-contained._

_Source: intro-ebpf-with-go — 0x02-trace-readline. License: see upstream._
