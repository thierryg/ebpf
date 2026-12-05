# 10 — Kyanos

[Kyanos](https://github.com/hengyoush/kyanos) is an eBPF-based network
analyzer: it captures requests and responses (HTTP, Redis, MySQL…) per
process or container and shows where the time is spent (process, kernel,
network), including TLS traffic decrypted with uprobes on the TLS library.

```sh
make deps
make                         # clone, build the eBPF backend, build kyanos
sudo make install
sudo kyanos watch            # every supported protocol (arrows or j/k to browse)
sudo kyanos watch http --path /abc   # HTTP requests on one path, with latency breakdown
sudo kyanos watch redis
sudo kyanos stat --slow --time 5     # slowest requests over 5 seconds
```

On kernels without BTF, the upstream build can embed BTF files
(`make btfgen BUILD_ARCH=x86_64 ARCH_BPF_NAME=x86`); see the project's README
for the supported kernels. Kyanos is third-party software with its own license.
