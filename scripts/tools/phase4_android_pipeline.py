#!/usr/bin/env python3
"""Fase 4: compila GDExtension Android, exporta APK debug con Gradle y (si hay dispositivo) instala, ejecuta y recoge telemetría.

Uso:
  python scripts/tools/phase4_android_pipeline.py
  python scripts/tools/phase4_android_pipeline.py --skip-build     # solo instalar/ejecutar/probar
  python scripts/tools/phase4_android_pipeline.py --build-only     # sin ADB
"""
from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
import time
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "games" / "retro_rpg" / "godot-projects" / "real-politics"
GDEXT = PROJECT / "gdextension"
APK = PROJECT / "builds" / "android" / "real-politics-debug.apk"
BUILD_DIR = PROJECT / "builds" / "android"
DEFAULT_GODOT = r"E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe"
DEFAULT_ADB = r"C:\Users\David\AppData\Local\Android\Sdk\platform-tools\adb.exe"
DEFAULT_SDK = Path(r"C:\Users\David\AppData\Local\Android\Sdk")
DEFAULT_NDK = DEFAULT_SDK / "ndk" / "29.0.14206865"
DEFAULT_JAVA = Path(r"C:\Program Files\Java\jdk-21")
PACKAGE = "com.realpolitics.rpg"
SO_NAME = "libreal_politics_native.android.template_debug.arm64.so"


def android_environment(sdk: Path, ndk: Path, java: Path) -> dict[str, str]:
    environment = os.environ.copy()
    environment["ANDROID_HOME"] = str(sdk)
    environment["ANDROID_SDK_ROOT"] = str(sdk)
    environment["ANDROID_NDK_ROOT"] = str(ndk)
    environment["JAVA_HOME"] = str(java)
    environment["PATH"] = os.pathsep.join([str(sdk / "platform-tools"), str(java / "bin"), environment.get("PATH", "")])
    return environment


def run(command: list[str], environment: dict[str, str] | None, timeout: float, log_path: Path | None = None, cwd: Path = ROOT) -> subprocess.CompletedProcess[str]:
    print("$ " + " ".join(command))
    result = subprocess.run(
        command,
        cwd=str(cwd),
        env=environment,
        text=True,
        encoding="utf-8",
        errors="replace",
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        timeout=timeout,
        check=False,
    )
    if log_path is not None:
        log_path.parent.mkdir(parents=True, exist_ok=True)
        log_path.write_text(result.stdout or "", encoding="utf-8")
    return result


def build_extension(environment: dict[str, str], ndk: Path) -> Path:
    log_path = ROOT / "builds" / "phase4_android_ext_build.log"
    result = run(
        [sys.executable, "-m", "SCons", "platform=android", "arch=arm64", "target=template_debug", f"ndk_version={ndk.name}", "-j8"],
        environment,
        600.0,
        log_path,
        GDEXT,
    )
    so_path = GDEXT / "bin" / "android" / SO_NAME
    if result.returncode != 0 or not so_path.is_file():
        print((result.stdout or "")[-2000:])
        raise RuntimeError(f"falló la compilación GDExtension Android; ver {log_path}")
    print(f"ANDROID_EXT_OK {so_path.relative_to(ROOT)} bytes={so_path.stat().st_size}")
    return so_path


def export_apk(godot_bin: str, environment: dict[str, str], skip_build: bool) -> Path:
    if skip_build and APK.is_file():
        print(f"ANDROID_APK_REUSE {APK.relative_to(ROOT)}")
        return APK
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    template_src = PROJECT / "android" / "build"
    command = [godot_bin, "--headless", "--path", str(PROJECT)]
    if not template_src.is_dir():
        command.append("--install-android-build-template")
    command.extend(["--export-debug", "Android", str(APK.relative_to(PROJECT))])
    log_path = ROOT / "builds" / "phase4_android_export.log"
    result = run(command, environment, 900.0, log_path)
    output = result.stdout or ""
    if result.returncode != 0 or not APK.is_file():
        print(output[-3000:])
        raise RuntimeError(f"falló la exportación Gradle Android; ver {log_path}")
    with zipfile.ZipFile(APK) as archive:
        names = archive.namelist()
    if f"lib/arm64-v8a/{SO_NAME}" not in names:
        raise RuntimeError(f"la APK no contiene lib/arm64-v8a/{SO_NAME}")
    pck_entries = [name for name in names if name.startswith("assets/") and (name.endswith(".pck") or "sparsepck" in name)]
    if not pck_entries:
        raise RuntimeError("la APK no contiene PCK de proyecto")
    print(f"ANDROID_BUILD_OK apk={APK.relative_to(ROOT)} bytes={APK.stat().st_size} gdextension={SO_NAME} pck={pck_entries[0]}")
    return APK


def connected_devices(adb: str, environment: dict[str, str]) -> list[str]:
    result = run([adb, "devices", "-l"], environment, 30.0)
    if result.returncode != 0:
        return []
    devices = []
    for line in (result.stdout or "").splitlines()[1:]:
        parts = line.split()
        if len(parts) >= 2 and parts[1] == "device":
            devices.append(parts[0])
    return devices


def run_on_device(adb: str, environment: dict[str, str], apk: Path, serial: str, duration: float) -> int:
    timestamp = time.strftime("%Y%m%d_%H%M%S")
    log_path = ROOT / "builds" / f"phase4_android_device_{timestamp}.log"
    log_lines: list[str] = []

    def adb_command(arguments: list[str], timeout: float = 60.0) -> subprocess.CompletedProcess[str]:
        result = run([adb, "-s", serial, *arguments], environment, timeout)
        log_lines.append(f"\n### adb {' '.join(arguments)} rc={result.returncode}\n{result.stdout or ''}")
        return result

    adb_command(["install", "-r", str(apk)], timeout=180.0)
    adb_command(["shell", "am", "force-stop", PACKAGE])
    adb_command(["logcat", "-c"])
    start = adb_command(["shell", "monkey", "-p", PACKAGE, "-c", "android.intent.category.LAUNCHER", "1"])
    if start.returncode != 0 or "Events injected: 1" not in (start.stdout or ""):
        print((start.stdout or "").strip())
        raise RuntimeError("no se pudo lanzar la app Android")
    time.sleep(max(5.0, duration))
    logcat = adb_command(["logcat", "-d", "-v", "time"], timeout=60.0)
    meminfo = adb_command(["shell", "dumpsys", "meminfo", PACKAGE], timeout=60.0)
    telemetry = adb_command(["shell", "run-as", PACKAGE, "cat", "files/logs/phase2_smoke.jsonl"], timeout=30.0)
    logcat_text = logcat.stdout or ""
    mem_text = meminfo.stdout or ""
    total_pss_mb = None
    match = re.search(r"TOTAL PSS:\s+(\d+)", mem_text)
    if match:
        total_pss_mb = int(match.group(1)) / 1024.0
    fps_value = None
    telemetry_text = telemetry.stdout or ""
    fps_match = re.findall(r"fps_avg=([0-9.]+)", telemetry_text)
    if fps_match:
        fps_value = float(fps_match[-1])
    errors = [line for line in logcat_text.splitlines() if re.search(r"FATAL EXCEPTION|SIGSEGV|SCRIPT ERROR|Godot.*ERROR", line)]
    log_lines.append(f"\n### resumen total_pss_mb={total_pss_mb} fps_avg={fps_value} errors={len(errors)}")
    log_path.write_text("".join(log_lines), encoding="utf-8")
    print(f"ANDROID_DEVICE_LOG {log_path.relative_to(ROOT)}")
    if errors:
        print("\n".join(errors[:10]))
        print("ANDROID_PIPELINE_FAIL errores en logcat")
        return 1
    if total_pss_mb is not None and total_pss_mb > 6144.0:
        print(f"ANDROID_PIPELINE_FAIL pico PSS {total_pss_mb:.1f} MB > 6 GB")
        return 1
    print(f"ANDROID_PIPELINE_OK device={serial} package={PACKAGE} pss_mb={total_pss_mb if total_pss_mb is not None else 'n/a'} fps_avg={fps_value if fps_value is not None else 'n/a'} log={log_path.relative_to(ROOT)}")
    return 0


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot-bin", default=os.environ.get("GODOT_BIN", DEFAULT_GODOT))
    parser.add_argument("--adb", default=str(DEFAULT_SDK / "platform-tools" / "adb.exe"))
    parser.add_argument("--android-sdk", type=Path, default=Path(os.environ.get("ANDROID_HOME", str(DEFAULT_SDK))))
    parser.add_argument("--android-ndk", type=Path, default=Path(os.environ.get("ANDROID_NDK_ROOT", str(DEFAULT_NDK))))
    parser.add_argument("--java-home", type=Path, default=Path(os.environ.get("JAVA_HOME", str(DEFAULT_JAVA))))
    parser.add_argument("--skip-ext", action="store_true")
    parser.add_argument("--skip-build", action="store_true")
    parser.add_argument("--build-only", action="store_true")
    parser.add_argument("--device", default=None)
    parser.add_argument("--duration", type=float, default=12.0)
    args = parser.parse_args()

    environment = android_environment(args.android_sdk, args.android_ndk, args.java_home)
    if not args.skip_build and not args.skip_ext:
        build_extension(environment, args.android_ndk)
    export_apk(args.godot_bin, environment, args.skip_build)
    if args.build_only:
        print("ANDROID_BUILD_ONLY_OK")
        return 0
    devices = connected_devices(args.adb, environment)
    if args.device:
        if args.device not in devices:
            print(f"ANDROID_DEVICE_PENDING requested={args.device} connected={devices or 'none'}")
            return 2
        return run_on_device(args.adb, environment, APK, args.device, args.duration)
    if not devices:
        print("ANDROID_DEVICE_PENDING no hay dispositivo ADB conectado; APK listo en", APK.relative_to(ROOT))
        return 0
    return run_on_device(args.adb, environment, APK, devices[0], args.duration)


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:  # noqa: BLE001
        print(f"PHASE4_ANDROID_FAIL: {exc}", file=sys.stderr)
        raise SystemExit(1)
