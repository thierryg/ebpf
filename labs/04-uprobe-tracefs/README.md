# 04 — uretprobe on bash's readline() through tracefs

Log every command line typed in bash by probing the **return** of the
`readline()` function in `/bin/bash`, without modifying or restarting bash
and without writing eBPF code.

```sh
sudo ./uprobe-bash-readline.sh start     # arm the uretprobe
bash                                     # in another terminal: start a NEW bash, type commands
sudo ./uprobe-bash-readline.sh watch     # Ctrl-C to stop
sudo ./uprobe-bash-readline.sh stop
```

Expected output:

```text
bash-6001 [000] ..... 901.234567: lm_readline: (0x55d0c1a2b3c4 <- 0x55d0c1b2a700) cmd="ls -l /tmp"
```

Under the hood:

```sh
readelf -W --dyn-syms /bin/bash | grep ' readline$'     # virtual address of readline
readelf -W -l /bin/bash                                  # LOAD segments: convert to a file offset
echo 'r:lm_readline /bin/bash:0xd5700 cmd=+0($retval):ustring' >> /sys/kernel/tracing/uprobe_events
echo 1 > /sys/kernel/tracing/events/uprobes/lm_readline/enable
```

- `r:` = return probe (uretprobe); `$retval` = return value of `readline()`,
  the line typed by the user; `+0(...):ustring` dereferences it in user memory.
- The offset (`0xd5700` here) **depends on the bash build**: the script
  computes it with `readelf`. On many PIE binaries the virtual address equals
  the file offset, but not always — hence the conversion.
- The probe applies to every process that maps this file: already running
  shells are traced too once they call `readline()` again.
- Same idea with bpftrace: `bpftrace -e 'uretprobe:/bin/bash:readline { printf("%s\n", str(retval)); }'`
