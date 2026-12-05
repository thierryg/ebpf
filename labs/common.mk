# common.mk -- shared build rules for the eBPF labs.
#
# Included by every lab Makefile. Variables can be overridden on the command
# line, e.g.:
#   make CLANG=clang-18 BPFTOOL=/usr/local/sbin/bpftool
#   make LIBBPF_CFLAGS=-I/opt/libbpf/include LIBBPF_LDLIBS="/opt/libbpf/lib/libbpf.a -lelf -lz"

# Rules below must not become the default goal of the including Makefile
.DEFAULT_GOAL := all

LABS_DIR  := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
VMLINUX_H := $(LABS_DIR)/include/vmlinux.h

CLANG   ?= clang
CC      ?= cc
BPFTOOL ?= bpftool
SUDO    ?= sudo
TRACEFS ?= /sys/kernel/tracing

# Kernel architecture name used by bpf_tracing.h (PT_REGS_* macros)
ARCH := $(shell uname -m | sed -e 's/x86_64/x86/' -e 's/aarch64/arm64/' \
          -e 's/riscv64/riscv/' -e 's/ppc64le/powerpc/' -e 's/s390x/s390/')

# Debian/Ubuntu keep <asm/types.h> under /usr/include/<multiarch>/: programs
# that include <linux/bpf.h> instead of vmlinux.h need that directory.
MULTIARCH := $(shell $(CC) -print-multiarch 2>/dev/null)

LIBBPF_CFLAGS ?= $(shell pkg-config --cflags libbpf 2>/dev/null)
LIBBPF_LDLIBS ?= $(shell pkg-config --libs libbpf 2>/dev/null || echo -lbpf) -lelf -lz

BPF_CFLAGS := -g -O2 -Wall -target bpf -D__TARGET_ARCH_$(ARCH) \
              -I$(LABS_DIR)/include $(LIBBPF_CFLAGS) \
              $(if $(MULTIARCH),-idirafter /usr/include/$(MULTIARCH))
USER_CFLAGS := -g -O2 -Wall $(LIBBPF_CFLAGS)

# vmlinux.h: every kernel type, generated from the running kernel's BTF.
# Shared by all labs; not versioned (it depends on the kernel).
$(VMLINUX_H):
	@test -r /sys/kernel/btf/vmlinux || { echo "no /sys/kernel/btf/vmlinux: kernel built without CONFIG_DEBUG_INFO_BTF" >&2; exit 1; }
	$(BPFTOOL) btf dump file /sys/kernel/btf/vmlinux format c > $@

# eBPF object (kernel side)
%.bpf.o: %.bpf.c
	$(CLANG) $(BPF_CFLAGS) -c $< -o $@

# libbpf skeleton: embeds the object and generates typed open/load/attach helpers
%.skel.h: %.bpf.o
	$(BPFTOOL) gen skeleton $< > $@
