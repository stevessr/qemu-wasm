#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Select existing QEMU system targets; 'all' is deliberately opt-in."""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def available_targets():
    suffix = "-softmmu.mak"
    return sorted(p.name.removesuffix(suffix)
                  for p in (ROOT / "configs" / "targets").glob(f"*{suffix}"))


def select_targets(selection):
    targets = available_targets()
    if not targets:
        raise ValueError("no QEMU system targets found")
    if selection == "all":
        return targets
    if selection not in targets:
        raise ValueError(f"invalid target {selection!r}; choose from {', '.join(targets)}")
    return [selection]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target")
    args = parser.parse_args()
    try:
        print(json.dumps(select_targets(args.target), separators=(",", ":")))
    except ValueError as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
