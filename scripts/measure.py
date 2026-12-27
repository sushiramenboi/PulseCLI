"""Measure local launch latency and host-only resource use in a 92x28 PTY."""
import math
import os
import platform
import resource
import select
import time

from smoke_terminal import terminal, wait_for


def main():
    print(platform.system(), platform.machine(), flush=True)
    samples = []
    for _ in range(25):
        start = time.perf_counter()
        with terminal("demo") as (fd, _):
            wait_for(fd, "HTTP 504")
            samples.append((time.perf_counter() - start) * 1000)
    samples.sort()
    for percentile in [50, 95, 99]:
        value = samples[math.ceil(len(samples) * percentile / 100) - 1]
        print(f"Demo launch, n=25, p{percentile} = {value:.2f} ms", flush=True)

    baseline = resource.getrusage(resource.RUSAGE_CHILDREN)
    start = time.perf_counter()
    with terminal() as (fd, _):
        wait_for(fd, "Host")
        while time.perf_counter() - start < 30:
            if select.select([fd], [], [], 0.2)[0]:
                os.read(fd, 65536)
    duration = time.perf_counter() - start
    current = resource.getrusage(resource.RUSAGE_CHILDREN)
    cpu = current.ru_utime + current.ru_stime - baseline.ru_utime - baseline.ru_stime
    print(f"Host-only, {duration:.1f}s, CPU = {100 * cpu / duration:.2f}% of one core")
    divisor = 1024 ** 2 if platform.system() == "Darwin" else 1024
    print(f"Peak child RSS across both scenarios = {current.ru_maxrss / divisor:.2f} MiB")


if __name__ == "__main__":
    main()
