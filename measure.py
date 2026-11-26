#!/usr/bin/env python3
"""Look for receive-only RF bursts using a bounded HackRF spectrum sweep."""

import argparse
import csv
import math
from pathlib import Path
import statistics
import subprocess
import sys
import tempfile


def summarize(path, start_mhz, stop_mhz, sweeps):
    bins = {}
    low_hz, high_hz = start_mhz * 1_000_000, stop_mhz * 1_000_000
    with path.open(newline="", encoding="ascii") as stream:
        for row in csv.reader(stream):
            if len(row) < 7:
                raise ValueError("Incomplete sweep row")
            start, step = int(row[2]), float(row[4])
            if not math.isfinite(step) or step <= 0:
                raise ValueError("Invalid FFT bin width")
            for index, field in enumerate(row[6:]):
                frequency = start + index * step
                if low_hz <= frequency < high_hz:
                    power = float(field)
                    if not math.isfinite(power):
                        raise ValueError("Non-finite sweep power")
                    bins.setdefault(frequency, []).append(power)

    if not bins or any(len(values) != sweeps for values in bins.values()):
        raise ValueError("Missing or incomplete sweep data")
    peak, frequency = max(
        (max(values) - statistics.median(values), frequency)
        for frequency, values in bins.items()
    )
    print(f"RX sweep passed. {sweeps} sweeps across {len(bins)} frequency bins.")
    print(f"Largest transient: {peak:.1f} dB above its bin median near {frequency / 1e6:.2f} MHz.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--range", nargs=2, type=int, metavar=("START_MHZ", "STOP_MHZ"),
                        default=(2400, 2500))
    parser.add_argument("--sweeps", type=int, default=150)
    args = parser.parse_args()
    start, stop = args.range
    if not 1 <= start < stop <= 6000 or stop - start > 200:
        parser.error("choose an increasing range from 1 to 6000 MHz, up to 200 MHz wide")
    if not 3 <= args.sweeps <= 1000:
        parser.error("choose between 3 and 1000 sweeps")

    runner = Path(__file__).resolve().with_name("hackrf-local")
    try:
        with tempfile.TemporaryDirectory(prefix="hackrf-measure-") as directory:
            capture = Path(directory) / "sweep.csv"
            subprocess.run(
                [runner, "hackrf_sweep", "-a", "0", "-p", "0", "-l", "32", "-g", "32",
                 "-f", f"{start}:{stop}", "-w", "250000", "-P", "estimate",
                 "-N", str(args.sweeps), "-r", capture],
                check=True,
                timeout=90,
            )
            summarize(capture, start, stop, args.sweeps)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        print(f"RF measurement failed: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
