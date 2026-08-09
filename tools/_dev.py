"""Start the backend, wait until it is ready, then start the frontend."""

from __future__ import annotations

import math
import os
import shutil
import signal
import subprocess
import sys
import time
from http.client import InvalidURL
from pathlib import Path
from urllib.error import URLError
from urllib.request import ProxyHandler, build_opener


TOOLS_DIR = Path(__file__).resolve().parent
REPO_ROOT = TOOLS_DIR.parent
IS_WINDOWS = os.name == "nt"


class ShutdownRequested(Exception):
    """Turn process termination signals into a controlled shutdown path."""

    def __init__(self, signum: int) -> None:
        self.signum = signum
        super().__init__(f"received signal {signum}")


def _request_shutdown(signum: int, _frame: object) -> None:
    raise ShutdownRequested(signum)


def _positive_number(name: str, default: float) -> float:
    raw = os.environ.get(name, str(default))
    try:
        value = float(raw)
    except ValueError as exc:
        raise ValueError(f"{name} 必须是正数，当前值：{raw}") from exc
    if not math.isfinite(value) or value <= 0:
        raise ValueError(f"{name} 必须是正数，当前值：{raw}")
    return value


def _port_number(name: str, default: int) -> int:
    raw = os.environ.get(name, str(default))
    try:
        value = int(raw)
    except ValueError as exc:
        raise ValueError(f"{name} 必须是 1 到 65535 的整数，当前值：{raw}") from exc
    if value < 1 or value > 65535:
        raise ValueError(f"{name} 必须是 1 到 65535 的整数，当前值：{raw}")
    return value


def _script_command(name: str) -> list[str]:
    if IS_WINDOWS:
        shell = shutil.which("pwsh") or shutil.which("powershell")
        if shell is None:
            raise RuntimeError("未找到 PowerShell，无法启动开发服务。")
        return [shell, "-NoProfile", "-File", str(TOOLS_DIR / f"{name}.ps1")]
    return ["/bin/sh", str(TOOLS_DIR / f"{name}.sh")]


def _spawn(name: str) -> subprocess.Popen[bytes]:
    kwargs: dict[str, object] = {"cwd": str(REPO_ROOT)}
    if IS_WINDOWS:
        kwargs["creationflags"] = subprocess.CREATE_NEW_PROCESS_GROUP
    else:
        kwargs["start_new_session"] = True
    print(f"正在启动{name}…", flush=True)
    return subprocess.Popen(_script_command(name), **kwargs)  # type: ignore[arg-type]


def _normalize_exit_code(exit_code: int) -> int:
    if not IS_WINDOWS and exit_code < 0:
        return 128 - exit_code
    return exit_code


def _terminate_tree(process: subprocess.Popen[bytes]) -> None:
    if process.poll() is not None:
        return

    if IS_WINDOWS:
        try:
            process.send_signal(signal.CTRL_BREAK_EVENT)
            process.wait(timeout=5)
            return
        except (OSError, subprocess.TimeoutExpired):
            pass
        subprocess.run(
            ["taskkill", "/PID", str(process.pid), "/T", "/F"],
            check=False,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        try:
            process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            pass
        return

    try:
        os.killpg(process.pid, signal.SIGTERM)
        process.wait(timeout=5)
    except ProcessLookupError:
        return
    except subprocess.TimeoutExpired:
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        try:
            process.wait(timeout=1)
        except subprocess.TimeoutExpired:
            pass


def _wait_for_backend(process: subprocess.Popen[bytes]) -> bool:
    port = _port_number("AXIS_SERVER_PORT", 8765)
    bind_host = os.environ.get("AXIS_SERVER_HOST", "127.0.0.1")
    if bind_host == "0.0.0.0":
        health_host = "127.0.0.1"
    elif bind_host in {"::", "[::]"}:
        health_host = "[::1]"
    elif ":" in bind_host and not bind_host.startswith("["):
        health_host = f"[{bind_host}]"
    else:
        health_host = bind_host
    health_url = os.environ.get(
        "AXIS_SERVER_HEALTH_URL", f"http://{health_host}:{port}/health/ready"
    )
    timeout = _positive_number("AXIS_DEV_READY_TIMEOUT", 30.0)
    deadline = time.monotonic() + timeout
    opener = build_opener(ProxyHandler({}))

    while time.monotonic() < deadline:
        exit_code = process.poll()
        if exit_code is not None:
            print(f"后端在 ready 前退出，退出码：{exit_code}", file=sys.stderr)
            return False
        try:
            with opener.open(health_url, timeout=1.0) as response:  # noqa: S310
                if 200 <= response.status < 300:
                    print("后端已 ready，开始启动前端。", flush=True)
                    return True
        except (InvalidURL, OSError, URLError):
            pass
        time.sleep(0.25)

    print(
        f"等待后端 ready 超时（{timeout:g} 秒）。可通过 AXIS_DEV_READY_TIMEOUT 调整。",
        file=sys.stderr,
    )
    return False


def main() -> int:
    missing = []
    if not (REPO_ROOT / "server" / "pyproject.toml").is_file():
        missing.append("server/pyproject.toml")
    if not (REPO_ROOT / "client" / "package.json").is_file():
        missing.append("client/package.json")
    if missing:
        print(
            "应用尚未初始化，缺少：" + "、".join(missing) + "。请先创建前后端工程。",
            file=sys.stderr,
        )
        return 2

    handled_signals = [signal.SIGTERM]
    sighup = getattr(signal, "SIGHUP", None)
    if sighup is not None:
        handled_signals.append(sighup)
    previous_handlers = {}
    for handled_signal in handled_signals:
        previous_handlers[handled_signal] = signal.getsignal(handled_signal)
        signal.signal(handled_signal, _request_shutdown)

    processes: list[subprocess.Popen[bytes]] = []
    try:
        server = _spawn("server")
        processes.append(server)
        if not _wait_for_backend(server):
            exit_code = server.poll()
            if exit_code not in (None, 0):
                return _normalize_exit_code(exit_code)
            return 1

        client = _spawn("client")
        processes.append(client)

        while True:
            for process in processes:
                exit_code = process.poll()
                if exit_code is not None:
                    return _normalize_exit_code(exit_code)
            time.sleep(0.25)
    except KeyboardInterrupt:
        print("收到中断，正在关闭开发服务…", flush=True)
        return 130
    except ShutdownRequested as exc:
        signal_name = signal.Signals(exc.signum).name
        print(f"收到 {signal_name}，正在关闭开发服务…", flush=True)
        return 128 + exc.signum
    except (OSError, RuntimeError, ValueError) as exc:
        print(str(exc), file=sys.stderr)
        return 2
    finally:
        for process in reversed(processes):
            _terminate_tree(process)
        for handled_signal, previous_handler in previous_handlers.items():
            signal.signal(handled_signal, previous_handler)


if __name__ == "__main__":
    raise SystemExit(main())
