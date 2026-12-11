#!/usr/bin/env bash
# Build an open-source little-endian MicroBlaze bare-metal toolchain
# (binutils 2.42 + GCC 13.3 C compiler + newlib/libgloss 4.4) on Ubuntu 24.04
# from the distribution source packages:
#   sudo apt-get install binutils-source gcc-13-source newlib-source \
#        libgmp-dev libmpfr-dev libmpc-dev texinfo flex bison
# Linux only. On Windows, use the mb-gcc shipped with Vitis instead.
# Usage: tools/build_mb_toolchain.sh [prefix]   (default: $HOME/mb-toolchain)
set -euo pipefail
PREFIX=${1:-$HOME/mb-toolchain}
TARGET=microblazeel-unknown-elf
WORK=${WORK:-$HOME/mb-toolchain-src}
JOBS=${JOBS:-$(nproc)}
mkdir -p "$WORK" "$PREFIX"
cd "$WORK"
unpack() { # tarball dir
  [ -d "$2" ] && return 0
  mkdir "$2" && tar -xJf "$1" -C "$2" --strip-components=1
}
unpack /usr/src/binutils/binutils-2.42.tar.xz binutils
unpack /usr/src/gcc-13/gcc-13.3.0.tar.xz gcc
unpack /usr/src/newlib/newlib-4.4.0.20231231.tar.xz newlib
export PATH="$PREFIX/bin:$PATH"

if [ ! -x "$PREFIX/bin/$TARGET-as" ]; then
  rm -rf b-binutils && mkdir b-binutils && cd b-binutils
  ../binutils/configure --target=$TARGET --prefix="$PREFIX" --disable-nls --disable-werror \
    --disable-gdb --disable-gdbserver --disable-sim --disable-libdecnumber --disable-readline
  make -j"$JOBS"
  make install
  cd ..
fi
if [ ! -x "$PREFIX/bin/$TARGET-gcc" ]; then
  rm -rf b-gcc1 && mkdir b-gcc1 && cd b-gcc1
  ../gcc/configure --target=$TARGET --prefix="$PREFIX" --enable-languages=c --with-newlib \
    --without-headers --disable-nls --disable-shared --disable-threads --disable-libssp \
    --disable-libgomp --disable-libquadmath --disable-multilib --disable-lto
  make -j"$JOBS" all-gcc all-target-libgcc
  make install-gcc install-target-libgcc
  cd ..
fi
if [ ! -f "$PREFIX/$TARGET/lib/libc.a" ]; then
  rm -rf b-newlib && mkdir b-newlib && cd b-newlib
  CFLAGS_FOR_TARGET="-O2 -g" ../newlib/configure --target=$TARGET --prefix="$PREFIX" \
    --disable-multilib --disable-newlib-supplied-syscalls --enable-newlib-reent-small --disable-nls
  make -j"$JOBS"
  make install
  cd ..
fi
"$PREFIX/bin/$TARGET-gcc" --version | head -1
echo "Toolchain ready: $PREFIX/bin/$TARGET-gcc"
