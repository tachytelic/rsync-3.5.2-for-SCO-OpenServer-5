#!/bin/sh
# Build rsync 3.5.2 natively on SCO OpenServer 5.0.7.
#
# Run this script ON the SCO machine, in a writable directory on /u1.
# It will:
#   1. Fetch rsync-3.5.2.tar.gz from samba.org (or use a local copy)
#   2. Unpack and apply patches/rsync-3.5.2-sco.patch
#   3. Add sco/sco_compat.c, which supplies strtoll
#   4. Configure with the optional dependencies disabled
#   5. Build with gmake and strip the result
#
# Output: ./rsync-3.5.2/rsync (about 494 KB stripped)
#
# Required on the box:
#   GCC 3.4.6          /usr/local/bin/gcc-3.4.6, from the gcc-sco package
#   bash               /usr/local/bin/bash, to run configure
#   /usr/gnu/bin/gmake, /usr/gnu/bin/gtar, /usr/gnu/bin/patch
#   curl or wget to fetch the tarball, or drop the tarball here yourself
#
# Honours $CC if you want a different compiler.

set -e

SCRIPT_DIR=`cd \`dirname "$0"\` && pwd`
PATCH="$SCRIPT_DIR/patches/rsync-3.5.2-sco.patch"
COMPAT="$SCRIPT_DIR/sco/sco_compat.c"

VERSION=3.5.2
TARBALL=rsync-${VERSION}.tar.gz
SRCDIR=rsync-${VERSION}
URL=https://download.samba.org/pub/rsync/src/${TARBALL}

PATH=/usr/local/bin:/usr/gnu/bin:/usr/ccs/bin:/usr/bin:/bin
export PATH

CC=${CC-/usr/local/bin/gcc-3.4.6}
BASH=/usr/local/bin/bash

if [ ! -x "$CC" ]; then
    echo "ERROR: no compiler at $CC" >&2
    echo "Install the gcc-sco package (GCC 3.4.6) first, or set \$CC." >&2
    exit 1
fi

if [ ! -x "$BASH" ]; then
    echo "ERROR: $BASH not found." >&2
    echo "rsync's configure needs bash; install the bash-sco package." >&2
    exit 1
fi

# GCC 2.95.3, which OpenServer ships, cannot build this release.
ccver=`"$CC" -dumpversion`
case "$ccver" in
    2.*)
        echo "ERROR: $CC is GCC $ccver, which cannot build rsync $VERSION." >&2
        echo "Use GCC 3.4.6 from the gcc-sco package." >&2
        exit 1
        ;;
esac
echo "Using $CC (GCC $ccver)"

if [ ! -f "$TARBALL" ]; then
    echo "Fetching $TARBALL"
    # `command -v` is not in SCO's Bourne /bin/sh, so look for the
    # binaries directly. /usr/local/bin/curl is the curl-sco build;
    # /usr/bin/curl is OpenServer's own, which is older but can fetch
    # over plain HTTP and usually manages this URL too.
    fetched=no
    for c in /usr/local/bin/curl /usr/bin/curl; do
        if [ "$fetched" = no ] && [ -x "$c" ]; then
            "$c" -LO "$URL" && fetched=yes
        fi
    done
    for w in /usr/local/bin/wget /usr/bin/wget; do
        if [ "$fetched" = no ] && [ -x "$w" ]; then
            "$w" "$URL" && fetched=yes
        fi
    done
    if [ "$fetched" = no ]; then
        echo "ERROR: could not fetch $TARBALL." >&2
        echo "Download it yourself and put it in this directory:" >&2
        echo "  $URL" >&2
        exit 1
    fi
fi

rm -rf "$SRCDIR"
gtar xzf "$TARBALL"
cd "$SRCDIR"

echo "Applying `basename \"$PATCH\"`"
patch -p1 < "$PATCH"

mkdir -p sco
cp "$COMPAT" sco/

echo "Configuring"
CONFIG_SHELL="$BASH" CC="$CC" CFLAGS="-O2" "$BASH" ./configure.sh \
    --disable-xxhash --disable-zstd --disable-lz4 --disable-md2man \
    --disable-openssl --disable-acl-support --disable-xattr-support \
    --disable-iconv --disable-iconv-open --disable-locale \
    --disable-ipv6 --disable-idn

echo "Building"
gmake

strip rsync
chmod 755 rsync

echo
echo "Built: `pwd`/rsync (`wc -c < rsync` bytes)"
./rsync --version | head -1
