# Build every lab that has something to compile.
#
#   make              build all labs (as an unprivileged user)
#   make vmlinux      generate include/vmlinux.h from the running kernel
#   make check-env    check kernel configuration and tools (tools/check-env.sh)
#   make clean        remove build products
#
# Loading programs needs root: see each lab's README (make load / make run).

BUILD_LABS := 01-hello-xdp 02-execve-tracer 07-libbpf-ringbuf 08-xdp-drop-icmp 09-tc-ingress
ALL_LABS   := $(BUILD_LABS) 10-kyanos

include common.mk

.PHONY: all vmlinux check-env lint clean $(BUILD_LABS)

all: $(BUILD_LABS)

$(BUILD_LABS): vmlinux
	$(MAKE) -C $@ build

vmlinux: $(VMLINUX_H)

check-env:
	tools/check-env.sh

lint:
	shellcheck tools/*.sh 03-kprobe-tracefs/*.sh 04-uprobe-tracefs/*.sh
	python3 -m py_compile 06-bcc/*.py

clean:
	for d in $(BUILD_LABS); do $(MAKE) -C $$d clean; done
	rm -f $(VMLINUX_H)
