# 07-libbpf-ringbuf -- execsnoop: libbpf skeleton, CO-RE, ring buffer.
#
#   make build             compile execsnoop (no root needed)
#   sudo ./execsnoop       run; Ctrl-C to stop
#
# Needs libbpf >= 0.8 (Debian/Ubuntu: libbpf-dev), libelf-dev, zlib1g-dev, clang, bpftool.

include ../../common.mk

APP := execsnoop

.PHONY: all build run clean

all: build

build: $(APP)

$(APP).bpf.o: $(APP).bpf.c $(APP).h $(VMLINUX_H)

$(APP).o: $(APP).c $(APP).h $(APP).skel.h
	$(CC) $(USER_CFLAGS) -c $< -o $@

$(APP): $(APP).o
	$(CC) $^ $(LIBBPF_LDLIBS) -o $@

run: $(APP)
	$(SUDO) ./$(APP)

clean:
	rm -f $(APP) *.o *.skel.h
