all:run

deps:
	sudo apt install linux-headers-$(uname -r) linux-tools-$(uname -r) libbpf-dev linux-libc-dev gcc make flex bison libjson-c-dev libelf-dev linux-tools-common linux-tools-generic build-essential dpkg-dev

check:
	@uname -r
	@ls -alh /usr/include/x86_64-linux-gnu/asm/types.h

build:check
	@clang -O2 -target bpf -c hello_bpf.c -o hello_bpf.o -I /usr/include/x86_64-linux-gnu/
	@ls -alh
	@file hello_bpf.o

clean:
	@rm -f hello_bpf.o
	
ifname:
	@ip a|grep mtu|awk '{ print $2 }' 

load:hello_bpf.o
	@sudo ip link set dev enp0s31f6 xdp obj hello_bpf.o sec xdp

run:build load
	@./bpftool version	
	@sudo ip link show dev enp0s31f6
	@sudo ./bpftool net
	@sudo ./bpftool prog
	@sudo cat /sys/kernel/debug/tracing/trace_pipe
	
unload:
	@sudo ip link set dev enp0s31f6 xdp off
	@sudo ip link show dev enp0s31f6
	
.PHONY: all check build ifname load run unload
	
