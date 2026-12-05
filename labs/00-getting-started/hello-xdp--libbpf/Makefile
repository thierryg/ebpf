# 01-hello-xdp -- attach a minimal XDP program with iproute2, inspect it with
# bpftool, read its output, detach it.
#
#   make build                 compile hello_xdp.bpf.o (no root needed)
#   make load   [IFACE=lo]     attach to IFACE (root)
#   make status [IFACE=lo]     show the attached program (root)
#   make trace                 follow bpf_printk output; Ctrl-C to stop (root)
#   make unload [IFACE=lo]     detach (root)
#
# IFACE defaults to the loopback interface, which is safe on any machine:
# run "ping -c3 127.0.0.1" in another terminal to generate packets.
# XDP_MODE: xdpgeneric (works everywhere), xdpdrv (native driver mode), xdp (auto).

IFACE    ?= lo
XDP_MODE ?= xdpgeneric

include ../../common.mk

OBJ := hello_xdp.bpf.o

.PHONY: all build load status trace unload clean

all: build

build: $(OBJ)
	@file $(OBJ)

load: $(OBJ)
	$(SUDO) ip link set dev $(IFACE) $(XDP_MODE) obj $(OBJ) sec xdp

status:
	ip link show dev $(IFACE)
	$(SUDO) $(BPFTOOL) net show dev $(IFACE)
	$(SUDO) $(BPFTOOL) prog show name hello_xdp

trace:
	$(SUDO) cat $(TRACEFS)/trace_pipe

unload:
	$(SUDO) ip link set dev $(IFACE) $(XDP_MODE) off

clean:
	rm -f $(OBJ)
