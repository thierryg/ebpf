# Makefile -- the eBPF examples SDK.
#
# `make` builds the curated, build-tested examples (marked ★ in the catalog):
# small libbpf CO-RE programs that compile with the shared common.mk, no root
# needed. The many upstream examples under each theme keep their own build
# files -- build those with the toolchain named in their README (see
# toolchains/README.md).

# Curated libbpf examples that build here (relative paths):
BUILD_EXAMPLES := \
	00-getting-started/hello-xdp--libbpf \
	tracing/execve-tracer--libbpf \
	maps-and-data/execsnoop-ringbuf--libbpf \
	networking/xdp-drop-icmp--libbpf \
	networking/tc-ingress--libbpf

VMLINUX_H := include/vmlinux.h
BPFTOOL   ?= bpftool

.PHONY: all vmlinux check-env lint clean $(BUILD_EXAMPLES)

all: $(BUILD_EXAMPLES)

$(BUILD_EXAMPLES): vmlinux
	$(MAKE) -C $@

# Generate vmlinux.h once from the running kernel's BTF (shared by all examples).
vmlinux: $(VMLINUX_H)
$(VMLINUX_H):
	@mkdir -p include
	$(BPFTOOL) btf dump file /sys/kernel/btf/vmlinux format c > $@

check-env:
	tools/check-env.sh

# Lint the shell scripts and byte-compile the Python examples.
# Lint only the curated scripts/tools of this repository. Upstream examples
# keep (and are responsible for) their own code.
lint:
	shellcheck tools/*.sh tracing/*--tracefs/*.sh
	python3 -m py_compile tracing/syscall-count--bcc/*.py

clean:
	@for d in $(BUILD_EXAMPLES); do $(MAKE) -C $$d clean 2>/dev/null || true; done
	rm -f $(VMLINUX_H)
	find . -name '__pycache__' -type d -exec rm -rf {} + 2>/dev/null || true
