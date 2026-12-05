# 09-tc-ingress -- attach a tc (traffic control) eBPF classifier with iproute2.
#
#   make build                 compile (no root needed)
#   make load   [IFACE=lo]     add a clsact qdisc and attach on ingress (root)
#   make status [IFACE=lo]     show the filter (root)
#   make trace                 follow bpf_printk output (root)
#   make unload [IFACE=lo]     remove the clsact qdisc and its filters (root)

IFACE ?= lo

include ../../common.mk

OBJ := tc_ingress.bpf.o

.PHONY: all build load status trace unload clean

all: build

$(OBJ): $(VMLINUX_H)

build: $(OBJ)
	@file $(OBJ)

# clsact: a pseudo-qdisc that provides the ingress and egress hooks.
# direct-action (da): the program's return code is the verdict (TC_ACT_*).
load: $(OBJ)
	$(SUDO) tc qdisc add dev $(IFACE) clsact
	$(SUDO) tc filter add dev $(IFACE) ingress bpf direct-action obj $(OBJ) sec tc

status:
	$(SUDO) tc filter show dev $(IFACE) ingress
	$(SUDO) $(BPFTOOL) net show dev $(IFACE)

trace:
	$(SUDO) cat $(TRACEFS)/trace_pipe

unload:
	-$(SUDO) tc qdisc del dev $(IFACE) clsact

clean:
	rm -f $(OBJ)
