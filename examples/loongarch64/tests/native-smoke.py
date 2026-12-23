#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Run the same freestanding guest as the browser and assert real UART bytes."""
import argparse
import selectors
import subprocess
import sys
import time


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("qemu")
    parser.add_argument("elf")
    args = parser.parse_args()
    argv = [
        args.qemu, "-machine", "virt", "-cpu", "la464", "-m", "1G",
        "-smp", "1", "-accel", "tcg,tb-size=64,thread=single",
        "-display", "none", "-serial", "stdio", "-monitor", "none",
        "-nodefaults", "-nic", "none", "-kernel", args.elf,
    ]
    process = subprocess.Popen(argv, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    selector = selectors.DefaultSelector()
    selector.register(process.stdout, selectors.EVENT_READ)
    output = bytearray()
    deadline = time.monotonic() + 60
    try:
        while time.monotonic() < deadline:
            if not selector.select(max(0, deadline - time.monotonic())):
                break
            chunk = process.stdout.read1(4096)
            if not chunk:
                break
            output.extend(chunk)
            sys.stdout.buffer.write(chunk)
            sys.stdout.buffer.flush()
            if b"LOONGARCH64_WASM_SMOKE_FAIL" in output:
                raise SystemExit("guest self-test failed")
            if b"LOONGARCH64_WASM_SMOKE_OK" in output:
                return
        raise SystemExit(f"guest did not emit a success marker (exit={process.poll()})")
    finally:
        selector.close()
        if process.poll() is None:
            process.terminate()
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()
        process.stdout.close()


if __name__ == "__main__":
    main()
