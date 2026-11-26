#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

release=2026.01.3
digest=d2b76a1115d9b4df648c29efb2f3c8e80009b7cf9a8adf37abbfdba72101b086
if [[ $(dpkg --print-architecture) != amd64 ]]; then
    echo 'This setup targets Ubuntu 26.04 amd64.' >&2
    exit 1
fi
mkdir -p .hackrf
stage=$(mktemp -d .hackrf/setup.XXXXXXXX)
trap 'rm -rf -- "$stage"' EXIT
(
    cd "$stage"
    mkdir root
    apt-get download "hackrf=$release-1" "libhackrf0=$release-1" dfu-util=0.11-3build1
    for package in ./*.deb; do
        dpkg-deb -x "$package" root
    done
    archive=hackrf-$release.tar.xz
    curl --fail --silent --show-error --location --retry 2 --output "$archive" \
        "https://github.com/greatscottgadgets/hackrf/releases/download/v$release/$archive"
    printf '%s  %s\n' "$digest" "$archive" | sha256sum --check -
    tar -xJf "$archive" --strip-components=1 \
        "hackrf-$release/firmware-bin/hackrf_one_usb.bin" \
        "hackrf-$release/firmware-bin/hackrf_one_usb.dfu"
    export LD_LIBRARY_PATH="$PWD/root/usr/lib/x86_64-linux-gnu"
    ./root/usr/bin/dfu-util --version
    ./root/usr/bin/hackrf_transfer -h >/dev/null 2>&1
)
install_dir=$(mktemp -d ".hackrf/env-$release.XXXXXXXX")
mv -- "$stage/root" "$stage/firmware-bin" "$install_dir/"
ln -s -- "${install_dir##*/}" "$stage/current"
mv -Tf -- "$stage/current" .hackrf/current
echo "HackRF $release is ready in .hackrf/current."
