#!/usr/bin/env python3
"""raid_calc.py - RAID usable-capacity calculator.

Author: Nafeesa Naveed

Usage:
    python3 raid_calc.py <level> <number_of_disks> <disk_size_GB>
    python3 raid_calc.py 5 3 5        # the DataVault /data array
    python3 raid_calc.py all 3 5      # compare every level
"""
import sys

# level: (minimum disks, function giving number of "data" disks, disks that may fail)
RAID_LEVELS = {
    "0":  (2, lambda n: n,      lambda n: 0),
    "1":  (2, lambda n: 1,      lambda n: n - 1),
    "5":  (3, lambda n: n - 1,  lambda n: 1),
    "6":  (4, lambda n: n - 2,  lambda n: 2),
    "10": (4, lambda n: n // 2, lambda n: 1),   # at least 1 (one per mirror pair)
}


def calculate(level, disks, size_gb):
    """Return a dict with the usable capacity of one RAID level."""
    if level not in RAID_LEVELS:
        raise ValueError(f"unsupported RAID level '{level}' (use 0, 1, 5, 6 or 10)")
    min_disks, data_disks, tolerance = RAID_LEVELS[level]
    if disks < min_disks:
        raise ValueError(f"RAID {level} needs at least {min_disks} disks, got {disks}")
    if level == "10" and disks % 2:
        raise ValueError("RAID 10 needs an even number of disks")
    raw = disks * size_gb
    usable = data_disks(disks) * size_gb
    return {
        "level": level,
        "raw": raw,
        "usable": usable,
        "overhead": raw - usable,
        "efficiency": usable / raw * 100,
        "tolerance": tolerance(disks),
    }


def show(r, disks, size_gb):
    print(f"RAID {r['level']:<3} {disks} x {size_gb:g} GB | raw {r['raw']:g} GB | "
          f"usable {r['usable']:g} GB | redundancy {r['overhead']:g} GB | "
          f"efficiency {r['efficiency']:.1f}% | disk failures survived: {r['tolerance']}")


def main():
    if len(sys.argv) != 4:
        print(__doc__)
        sys.exit(1)
    level = sys.argv[1].lower()
    try:
        disks = int(sys.argv[2])
        size_gb = float(sys.argv[3])
        if disks <= 0 or size_gb <= 0:
            raise ValueError
    except ValueError:
        print("ERROR: number of disks must be a positive integer and size a positive number")
        sys.exit(1)

    levels = RAID_LEVELS if level == "all" else [level]
    status = 0
    for lv in levels:
        try:
            show(calculate(lv, disks, size_gb), disks, size_gb)
        except ValueError as err:
            print(f"RAID {lv:<3} not possible: {err}")
            status = 1 if level != "all" else status
    sys.exit(status)


if __name__ == "__main__":
    main()
