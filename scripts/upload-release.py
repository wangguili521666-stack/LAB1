"""Upload a release with scp and sample the received file size over SSH."""
import subprocess
import sys
import time
from pathlib import Path


def upload(archive, host, options, interval=60):
    destination = "/opt/lab1/incoming"
    remote_file = f"{destination}/{archive.name}"
    total = archive.stat().st_size
    print(f"[deploy] 开始上传 {archive.name}，共 {total} 字节", flush=True)
    started = previous_time = time.monotonic()
    previous_size = 0
    # remote-release.sh validates the archive basename before invoking this helper.
    sample = [
        "ssh", *options, host,
        f"if test -f '{remote_file}'; then stat -c %s '{remote_file}'; else echo 0; fi",
    ]
    command = [
        "scp", *options, str(archive), f"{archive}.sha256", "scripts/server-release.sh",
        f"{host}:{destination}/",
    ]
    process = subprocess.Popen(command)
    try:
        while True:
            try:
                status = process.wait(timeout=interval)
                break
            except subprocess.TimeoutExpired:
                pass
            try:
                probe = subprocess.run(sample, capture_output=True, timeout=20, check=True)
                size = int(probe.stdout.strip())
            except (subprocess.SubprocessError, OSError, ValueError):
                print("[deploy] 无法采样远端文件大小，上传仍在进行", flush=True)
                continue
            now = time.monotonic()
            rate = (size - previous_size) / (now - previous_time) / 1024
            print(f"[deploy] 远端文件 {size}/{total} 字节，最近 {now - previous_time:.0f}s "
                  f"增长 {size - previous_size} 字节，{rate:.1f} KiB/s", flush=True)
            previous_size, previous_time = size, now
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()

    elapsed = time.monotonic() - started
    if status:
        print(f"[deploy] SCP 上传失败，退出码 {status}，耗时 {elapsed:.1f}s", flush=True)
        return status if status > 0 else 128 - status
    print(f"[deploy] SCP 上传完成，耗时 {elapsed:.1f}s", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(upload(Path(sys.argv[1]), sys.argv[2], sys.argv[3:]))
