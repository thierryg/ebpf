# 08-xdp-drop-icmp -- the "simple filter" example of the slides: an XDP
# program that drops ICMP, a counter map, and a libbpf loader using a skeleton.
#
#   make build                 compile (no root needed)
#   sudo ./simple_filter lo    run; Ctrl-C detaches the program
#
# Alternative without the loader (iproute2 + bpftool):
#   make load IFACE=lo ; make count ; make unload IFACE=lo

IFACE    ?= lo
XDP_MODE ?= xdpgeneric

include ../../common.mk

APP := simple_filter

.PHONY: all build load count unload clean

all: build

build: $(APP)

$(APP).o: $(APP).c $(APP).skel.h
	$(CC) $(USER_CFLAGS) -c $< -o $@

$(APP): $(APP).o
	$(CC) $^ $(LIBBPF_LDLIBS) -o $@

load: $(APP).bpf.o
	$(SUDO) ip link set dev $(IFACE) $(XDP_MODE) obj $< sec xdp

count:
	$(SUDO) $(BPFTOOL) map dump name drop_count

unload:
	$(SUDO) ip link set dev $(IFACE) $(XDP_MODE) off

clean:
	rm -f $(APP) *.o *.skel.h
