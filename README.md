# rsync 3.5.2 for SCO OpenServer 5

A working build of [rsync 3.5.2](https://rsync.samba.org/) for
**SCO OpenServer 5.0.7**.

```
$ rsync --version
rsync  version 3.5.2  protocol version 33
Copyright (C) 1996-2026 by Andrew Tridgell, Wayne Davison, and others.
```

Just want to run it? Skip to **[Install](#install)**.

## Requirements

None. The binary is about 494 KB and links only against
`/usr/lib/libc.so.1` and `/usr/lib/libsocket.so.2`, both of which are on
every OpenServer 5.0.7 install. zlib and popt are compiled in.

## Install

Two ways. The VOLs package is the tidier one if you want `custom` to
track the software; the tarball is fine if you just want the binary.

### As a VOLs package (installs with `custom`)

`custom`-installable media, for installing through Software Manager
rather than by unpacking a tarball. It registers the component, creates
the `/usr/local` export symlinks, verifies and removes cleanly.

Fetch and install it on the box, as root:

```sh
/usr/local/bin/curl -LO https://github.com/tachytelic/rsync-3.5.2-for-SCO-OpenServer-5/releases/download/v2.0.0/rsync-3.5.2-vols.tar.gz
gzip -dc rsync-3.5.2-vols.tar.gz | tar xvf -
/etc/custom -i -z `pwd`/rsync-3.5.2-vols -p Tachytelic:RSYNC
```

The same `VOL.000.*` files are in `vols/` in this repository if you would
rather copy them across yourself.

Check it, and remove it, with:

```sh
/etc/custom -p Tachytelic:RSYNC -v strict
/etc/custom -p Tachytelic:RSYNC -r
```

Files land under `/opt/K/Tachytelic/RSYNC/3.5.2/`, exported to
`/usr/local/bin/rsync`, `/usr/local/share/man/man1/rsync.1` and
`/usr/local/share/man/man5/rsyncd.conf.5`.

For `man rsync` to find those pages, `/usr/local/share/man` needs to be
on your `MANPATH`:

```sh
MANPATH=/usr/local/share/man:/usr/man; export MANPATH
```

### As a plain binary

```sh
/usr/local/bin/curl -LO https://github.com/tachytelic/rsync-3.5.2-for-SCO-OpenServer-5/releases/download/v2.0.0/rsync
chmod 755 rsync
mv rsync /usr/local/bin/rsync
rsync --version
```

> **Fresh SCO box with no TLS?** Install
> [curl with TLS](https://github.com/tachytelic/curl-7.88.1-for-SCO-OpenServer-5)
> first. That is the only file that has to come across by `scp`; after
> it, everything on tachytelic/* fetches over HTTPS from GitHub.

`/usr/local/bin` is last on OpenServer's default `PATH`, so if your box
already has an rsync in `/usr/bin` that one still wins. Call
`/usr/local/bin/rsync` directly, or put `/usr/local/bin` earlier in your
own `PATH`, if you want the new one.

## Try it

```sh
mkdir /tmp/src /tmp/dst
echo hello > /tmp/src/file1
echo world > /tmp/src/file2
rsync -avh /tmp/src/ /tmp/dst/
diff -r /tmp/src /tmp/dst    # no output: identical
```

## What works

- Local synchronisation (`rsync -av source/ dest/`)
- Remote synchronisation over ssh (`rsync -avz user@host:path/ ./`)
- The standard transfer options: `-a`, `-v`, `-h`, `-z`, `-P`,
  `--delete`, `--max-size`, `--min-size`, `--bwlimit` and the rest
- Hard links, symlinks, special files, permissions, mtimes
- Delta transfer, `--inplace`, `--append`, batch files
- Daemon mode (`rsyncd`)
- Socketpairs, atimes, stop-at

## What is not included

Compiled out, because they need libraries OpenServer does not have:

- ACLs and extended attributes
- `--iconv` character set conversion
- IPv6
- zstd, lz4 and xxhash (use `-z` for zlib compression instead)
- OpenSSL MD5 and the assembler optimisations (the portable C
  implementations are used, which are slightly slower)
- IDN hostname support
- Locale handling (the C locale is always used)

## Platform limitations

- **Files are limited to 2 GB.** OpenServer's `off_t` is 32 bits and it
  has no large file API.
- **`--max-size` and `--min-size` accept values below 1 GB**
  (1073741823 bytes and under). rsync derives its ceiling from `SIZE_MAX`,
  which OpenServer's `<stdint.h>` sets to `INT32_MAX`.
- **No symlink race protection.** rsync 3.4.0 added hardening that opens
  files with `O_NOFOLLOW` so a symlink swapped in mid transfer is
  refused. OpenServer has neither `O_NOFOLLOW` nor the `openat()` family,
  so there is no way to express that operation and the protection is
  absent. It matters only when synchronising against a peer or a
  directory tree you do not trust.

## Building from source

You do not need to do this. `prebuilt/rsync` is what `build.sh`
produces, and the VOLs package in `vols/` is built from it. To rebuild
anyway, copy this directory to the SCO box and run it there, in a
writable directory on `/u1`:

```sh
cd /u1/rsync-build
./build.sh
```

It fetches the tarball, applies the patch, builds and strips.

### What the build needs

| | |
|---|---|
| GCC 3.4.6 | `/usr/local/bin/gcc-3.4.6`. The GCC 2.95.3 that OpenServer ships cannot build this release, and `build.sh` checks for that and stops. Set `$CC` if yours is somewhere else. |
| bash | `/usr/local/bin/bash`, from [bash for SCO](https://github.com/tachytelic/Bash-5.2-for-SCO-OpenServer-5). rsync's `configure` needs it; either 5.2 or 3.2.57 serves. |
| gmake, gtar, patch | `/usr/gnu/bin`, all stock. |

### What the patch does

`patches/rsync-3.5.2-sco.patch` has three hunks:

- `rsync.h`: define `O_NOFOLLOW` and the `AT_*` flags, which OpenServer
  does not have, so rsync's portability fallbacks compile.
- `popt/system.h`: declare `strtoll`, so popt sees its `long long` return
  type. Without the declaration the overflow check on integer options
  such as `--timeout` and `--port` does not work.
- `Makefile.in`: link `sco/sco_compat.c`, which supplies `strtoll`.
  OpenServer's libc has `strtol` but none of the C99 `long long`
  parsers.

`sco/test-on-sco.sh` is the functional test used to check a build. Run
it on the box with the path to the binary:

```sh
sh sco/test-on-sco.sh /usr/local/bin/rsync /u1/rsynctest
```

## Repository layout

```
prebuilt/
  rsync                       Stripped binary, ready to install  <- start here
vols/
  VOL.000.000 .001 .002       custom-installable media

build.sh                      Native build script (run on the SCO box)
patches/
  rsync-3.5.2-sco.patch       O_NOFOLLOW and AT_* definitions
sco/
  sco_compat.c                strtoll
  test-on-sco.sh              Functional test
```

## License

rsync is copyright Andrew Tridgell, Wayne Davison and others, and is
distributed under the GNU GPLv3. See
[the upstream COPYING](https://github.com/RsyncProject/rsync/blob/master/COPYING).

The patch, `sco_compat.c` and `build.sh` in this repository are released
under the MIT license. See [LICENSE](LICENSE).

The bundled `prebuilt/rsync` is rsync 3.5.2 built with the included
patch, and is therefore covered by the GPLv3.

## See also

If you're keeping a SCO OpenServer 5 box alive, head over to
[my SCO OpenServer 5 binaries page](https://scoexpert.com/guides/sco-openserver-5-binaries/)
to find other compiled software for the SCO OpenServer (bash, tar,
wget, lzop, …) along with notes on running these systems day to day.
