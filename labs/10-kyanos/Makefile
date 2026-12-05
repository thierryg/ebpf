# 10-kyanos -- build Kyanos (https://github.com/hengyoush/kyanos), an eBPF
# network traffic analyzer, from its sources.
#
#   make deps        check the build dependencies
#   make             clone, build the eBPF part, build kyanos
#   make install     install to /usr/local/bin (root)
#   make clean       remove the clone

DEPS := pkgconf libelf-dev golang clang llvm linux-tools-common linux-tools-generic
REPO := https://github.com/hengyoush/kyanos
PREFIX ?= /usr/local

.PHONY: all deps clone build-bpf build check install uninstall clean

all: clone build-bpf build check

deps:
	@for pkg in $(DEPS); do \
	  dpkg -s $$pkg >/dev/null 2>&1 || { echo "missing: $$pkg (sudo apt install $$pkg)"; exit 1; }; \
	done
	@echo "all dependencies are installed"

kyanos/.git:
	git clone --recurse-submodules $(REPO) kyanos

clone: kyanos/.git

build-bpf: clone
	$(MAKE) -C kyanos build-bpf

build: build-bpf
	$(MAKE) -C kyanos

check:
	@ls -alh kyanos/kyanos && file kyanos/kyanos

install:
	sudo install -m 755 kyanos/kyanos $(PREFIX)/bin/kyanos

uninstall:
	sudo rm -f $(PREFIX)/bin/kyanos

clean:
	rm -rf kyanos
