#!/bin/sh
exec "$(dirname "$0")/llvm-mingw/bin/x86_64-w64-mingw32-clang++" "$@"
