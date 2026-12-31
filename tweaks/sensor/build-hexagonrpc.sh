#!/usr/bin/env bash
set -euo pipefail

HEXAGONRPC_DEFAULT_VERSION=0.5.0

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
source "$script_dir/build-common.sh"

case "$#:${1-}" in
    0:|1:--fetch|1:--extract) ;;
    *) printf 'Usage: %s [--fetch|--extract]\n' "$0" >&2; exit 2 ;;
esac
stage=${1-}
version=${HEXAGONRPC_VERSION:-$HEXAGONRPC_DEFAULT_VERSION}
root=${HEXAGON_RPC_BUILD_ROOT:-"$script_dir/.work/hexagonrpc-$version"}
source_dir=$root/src
build_dir=$root/meson-build
cross_file=$root/aarch64-cross.ini

prepare_source "$stage" \
    "https://github.com/linux-msm/hexagonrpc/archive/refs/tags/v$version.tar.gz" \
    "$root/hexagonrpc.tar.gz" "$source_dir"
if [[ -n $stage ]]; then
    exit 0
fi

compiler=$(python3 - "${CC-cc}" <<'PY'
import shlex
import shutil
import sys

try:
    command = shlex.split(sys.argv[1])
except ValueError as exc:
    sys.exit(f"Invalid CC: {exc}")
if not command:
    sys.exit("CC must name a C compiler")
compiler = shutil.which(command[0])
if compiler is None:
    sys.exit(f"C compiler not found: {command[0]}")
command[0] = compiler
print(", ".join("'" + arg.replace("\\", "\\\\").replace("'", "\\'") + "'" for arg in command))
PY
)

cat > "$cross_file" <<EOF
[binaries]
c = [$compiler]
ar = 'ar'
strip = 'strip'
ranlib = 'ranlib'
pkg-config = 'pkg-config'
cmake = 'cmake'

[host_machine]
system = 'linux'
cpu_family = 'aarch64'
cpu = 'aarch64'
endian = 'little'

[properties]
needs_exe_wrapper = true
EOF

printf 'Configuring and building hexagonrpc %s\n' "$version"
setup=(meson setup)
if [[ -f $build_dir/build.ninja ]]; then
    setup+=(--reconfigure)
fi
"${setup[@]}" "$build_dir" "$source_dir" \
    --cross-file "$cross_file" \
    --prefix /usr \
    --libdir=lib \
    --buildtype=release
ninja -C "$build_dir"
