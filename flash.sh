#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

if [[ ! -d .hackrf/current ]]; then
    echo 'Run ./setup.sh first.' >&2
    exit 1
fi
exec 9>.hackrf/flash.lock
flock -n 9 || { echo 'Another flash operation is running.' >&2; exit 1; }

info=$(./hackrf-local hackrf_info)
if [[ $(grep -c '^Found HackRF$' <<< "$info") != 1 ]] ||
    ! grep -Eq '^Board ID Number: [24] \(HackRF One\)$' <<< "$info"; then
    echo 'Connect exactly one HackRF One before flashing.' >&2
    exit 1
fi
serial=$(awk '/^Serial number:/ {print $NF}' <<< "$info")
if [[ ! $serial =~ ^[[:xdigit:]]{32}$ ]]; then
    echo 'Could not determine the device serial number.' >&2
    exit 1
fi

firmware=$(realpath .hackrf/current)/firmware-bin/hackrf_one_usb.bin
digest=1d5f36c702677bc47086403c8e8c8a650d47d892a3c791e2dc9a7fa2bab1d72b
printf '%s  %s\n' "$digest" "$firmware" | sha256sum --check --status
size=$(stat -c '%s' "$firmware")

backup=$(mktemp -d .hackrf/flash.XXXXXXXX)
echo "Local backup directory $backup"
./hackrf-local hackrf_spiflash -d "$serial" -r "$backup/original.bin"
./hackrf-local hackrf_spiflash -d "$serial" -r "$backup/second-read.bin"
test "$(stat -c '%s' "$backup/original.bin")" -eq 1048576
cmp "$backup/original.bin" "$backup/second-read.bin"
echo 'Original SPI flash backup verified.'

./hackrf-local hackrf_spiflash -d "$serial" -w "$firmware"
./hackrf-local hackrf_spiflash -d "$serial" -l "$size" -r "$backup/programmed.bin"
cmp "$firmware" "$backup/programmed.bin"
echo 'SPI flash readback matches the release image.'

./hackrf-local hackrf_spiflash -d "$serial" -R
for attempt in {1..20}; do
    if info=$(./hackrf-local hackrf_info 2>/dev/null) &&
        grep -Fqx "Serial number: $serial" <<< "$info" &&
        grep -Eq '^Firmware Version: 2026\.01\.3 \(API:' <<< "$info"; then
        grep '^Firmware Version:' <<< "$info"
        exit 0
    fi
    sleep 0.5
done
echo 'Firmware readback passed. Press RESET or reconnect USB and run hackrf_info to check boot.' >&2
exit 1
