#!/usr/bin/env python3
"""Banco de pruebas del spike de voz PC «El expediente de la fuente vacía».

Uso:
  python scripts/tools/voice_spike_pc.py --install-voice
  python scripts/tools/voice_spike_pc.py --selftest
  python scripts/tools/voice_spike_pc.py --play

Dependencias locales (ignoradas por Git) en builds/voice/:
- whisper.cpp v1.9.6 compilado (whisper-cli.exe) + ggml-base-q5_1.bin (MIT).
- Piper 1.9.2 en builds/voice/piper_wheel + voz es_ES-davefx-medium (CC0, dataset CC0).
El GGUF Qwen2.5-0.5B Q4_K_M del proyecto se reutiliza para el color LLM.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "games/retro_rpg/godot-projects/real-politics"
EXE = PROJECT / "builds/windows/real-politics.exe"
FIXED_EXE = PROJECT / "builds/windows/real-politics-fixed.exe"
VOICE_DIR = ROOT / "builds/voice"
WHISPER_DIR = VOICE_DIR / "whisper.cpp-1.9.6"
WHISPER_BUILD = VOICE_DIR / "whisper-build"
WHISPER_BIN = WHISPER_BUILD / "bin/whisper-cli.exe"
WHISPER_MODEL = VOICE_DIR / "ggml-base-q5_1.bin"
WHISPER_MODEL_SMALL = VOICE_DIR / "ggml-small-q5_1.bin"
PIPER_DIR = VOICE_DIR / "piper_wheel"
PIPER_BIN = PIPER_DIR / "bin/piper.exe"
PIPER_VOICE = VOICE_DIR / "piper_voices/es_ES-davefx-medium.onnx"
PIPER_VOICE_JSON = VOICE_DIR / "piper_voices/es_ES-davefx-medium.onnx.json"
MODEL = ROOT / "builds/models/Qwen3-1.7B-Q4_K_M.gguf"
FALLBACK_MODEL = ROOT / "builds/models/qwen2.5-0.5b-instruct-q4_k_m.gguf"
DEFAULT_GODOT = Path(r"E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe")
DEFAULT_EXE = EXE
WHISPER_PROMPT = "Auditoría del expediente de la fuente en el ayuntamiento. Marcelino, Nieves y Roque. Hola, buenos días."


def active_exe() -> Path:
    candidates = [path for path in (PROJECT / "builds/windows").glob("real-politics*.exe") if path.is_file()]
    if not candidates:
        return EXE
    return max(candidates, key=lambda path: path.stat().st_mtime)
REPORT = ROOT / "builds/reviews/voice_spike_selftest.json"
WHISPER_ZIP_URL = "https://github.com/ggml-org/whisper.cpp/archive/refs/tags/v1.9.6.zip"
WHISPER_MODEL_URL = "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base-q5_1.bin?download=true"
PIPER_WHEEL_URL = "https://github.com/OHF-Voice/piper1-gpl/releases/download/v1.9.2/piper_tts-1.9.2-cp39-abi3-win_amd64.whl"
PIPER_VOICE_BASE = "https://huggingface.co/rhasspy/piper-voices/resolve/main/es/es_ES/davefx/medium"


def exists_voice_deps() -> list[str]:
    checks = {
        "whisper_bin": WHISPER_BIN,
        "whisper_model": WHISPER_MODEL,
        "piper_bin": PIPER_BIN,
        "piper_voice": PIPER_VOICE,
        "piper_voice_json": PIPER_VOICE_JSON,
    }
    return [name for name, path in checks.items() if not path.is_file()]


def download(url: str, destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    if destination.is_file() and destination.stat().st_size > 0:
        print(f"VOICE_DEP_OK existente={destination.relative_to(ROOT)}")
        return
    print(f"VOICE_DEP_DOWNLOAD {url.split('?')[0]} -> {destination.relative_to(ROOT)}")
    request = urllib.request.Request(url, headers={"User-Agent": "real-politics-voice-spike/1.0"})
    temporary = destination.with_suffix(destination.suffix + ".part")
    with urllib.request.urlopen(request, timeout=180) as response, temporary.open("wb") as handle:
        while True:
            chunk = response.read(1024 * 1024)
            if not chunk:
                break
            handle.write(chunk)
    temporary.replace(destination)


def install_voice() -> int:
    try:
        VOICE_DIR.mkdir(parents=True, exist_ok=True)
        if not WHISPER_DIR.is_dir():
            archive = VOICE_DIR / "whisper.cpp.zip"
            download(WHISPER_ZIP_URL, archive)
            with zipfile.ZipFile(archive) as zip_handle:
                zip_handle.extractall(VOICE_DIR)
        download(WHISPER_MODEL_URL, WHISPER_MODEL)
        if not WHISPER_BIN.is_file():
            vs_where = Path(r"C:\Program Files (x86)\Microsoft Visual Studio\Installer\vswhere.exe")
            vs_path = subprocess.run([str(vs_where), "-latest", "-products", "*", "-requires", "Microsoft.VisualStudio.Component.VC.Tools.x86.x64", "-property", "installationPath"], capture_output=True, text=True, check=True).stdout.strip()
            vcvars = Path(vs_path) / "VC/Auxiliary/Build/vcvars64.bat"
            script = VOICE_DIR / "build_whisper.ps1"
            script.write_text(
                "$ErrorActionPreference = 'Stop'\n"
                f"$command = 'call \"{vcvars}\" >nul && cmake -S \"{WHISPER_DIR}\" -B \"{WHISPER_BUILD}\" -G Ninja -DCMAKE_BUILD_TYPE=Release -DWHISPER_BUILD_TESTS=OFF -DWHISPER_BUILD_EXAMPLES=ON -DWHISPER_BUILD_SERVER=OFF -DBUILD_SHARED_LIBS=OFF && cmake --build \"{WHISPER_BUILD}\" --target whisper-cli -j 8'\n"
                "& cmd.exe /c $command\n"
                "if ($LASTEXITCODE -ne 0) { throw \"whisper build failed\" }\n",
                encoding="utf-8",
            )
            result = subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(script)], capture_output=True, text=True, encoding="utf-8", errors="replace")
            if result.returncode != 0 or not WHISPER_BIN.is_file():
                print((result.stdout + result.stderr)[-2500:])
                raise RuntimeError("falló la compilación de whisper.cpp")
        if not PIPER_BIN.is_file():
            result = subprocess.run([sys.executable, "-m", "pip", "install", "--target", str(PIPER_DIR), PIPER_WHEEL_URL], capture_output=True, text=True, encoding="utf-8", errors="replace")
            if result.returncode != 0 or not PIPER_BIN.is_file():
                print((result.stdout + result.stderr)[-2500:])
                raise RuntimeError("falló la instalación de Piper")
        download(f"{PIPER_VOICE_BASE}/es_ES-davefx-medium.onnx", PIPER_VOICE)
        download(f"{PIPER_VOICE_BASE}/es_ES-davefx-medium.onnx.json", PIPER_VOICE_JSON)
    except Exception as error:  # noqa: BLE001
        print(f"VOICE_INSTALL_FAIL {error}")
        return 1
    missing = exists_voice_deps()
    if missing:
        print(f"VOICE_INSTALL_FAIL faltan={','.join(missing)}")
        return 1
    print("VOICE_INSTALL_OK whisper=v1.9.6 piper=1.9.2 voice=es_ES-davefx-medium")
    return 0


def voice_environment(*, force_model: bool = True, prefer_quality_stt: bool = False) -> dict[str, str]:
    env = os.environ.copy()
    if force_model and not env.get("RP_VOICE_MODEL"):
        if MODEL.is_file():
            env["RP_VOICE_MODEL"] = str(MODEL)
        elif FALLBACK_MODEL.is_file():
            env["RP_VOICE_MODEL"] = str(FALLBACK_MODEL)
    env["RP_WHISPER_BIN"] = str(WHISPER_BIN)
    env["RP_WHISPER_MODEL"] = str(WHISPER_MODEL_SMALL if prefer_quality_stt and WHISPER_MODEL_SMALL.is_file() else WHISPER_MODEL)
    env["RP_PIPER_BIN"] = str(PIPER_BIN)
    env["RP_PIPER_VOICE"] = str(PIPER_VOICE)
    env["RP_PIPER_PYTHONPATH"] = str(PIPER_DIR)
    previous_pythonpath = env.get("PYTHONPATH", "")
    env["PYTHONPATH"] = str(PIPER_DIR) + (os.pathsep + previous_pythonpath if previous_pythonpath else "")
    return env


def clean_whisper_output(text: str) -> str:
    lines = []
    for line in text.splitlines():
        stripped = line.strip()
        if not stripped:
            continue
        if stripped.startswith(("whisper_", "ggml_", "system_info", "main:", "read_audio", "error:", "warning:")):
            continue
        lines.append(stripped)
    return " ".join(lines).strip()


def audio_loop_test() -> dict:
    if exists_voice_deps():
        return {"ok": False, "error": "missing " + ",".join(exists_voice_deps())}
    env = voice_environment()
    wav_path = VOICE_DIR / "selftest_tts.wav"
    phrase = "Por favor, vengo a auditar la fuente del ayuntamiento."
    tts_start = time.monotonic()
    piper = subprocess.run([str(PIPER_BIN), "--model", str(PIPER_VOICE), "--output_file", str(wav_path)], input=phrase, text=True, capture_output=True, env=env, timeout=120)
    tts_ms = round((time.monotonic() - tts_start) * 1000)
    if piper.returncode != 0 or not wav_path.is_file():
        return {"ok": False, "error": "piper_failed", "stderr": (piper.stderr or "")[-500:]}
    stt_start = time.monotonic()
    stt_base = VOICE_DIR / "selftest_stt"
    stt_model = WHISPER_MODEL_SMALL if WHISPER_MODEL_SMALL.is_file() else WHISPER_MODEL
    whisper = subprocess.run([str(WHISPER_BIN), "-m", str(stt_model), "-f", str(wav_path), "-nt", "-t", "8", "-l", "es", "-sns", "--prompt", WHISPER_PROMPT, "-otxt", "-of", str(stt_base)], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=120)
    stt_ms = round((time.monotonic() - stt_start) * 1000)
    transcript_path = stt_base.with_suffix(".txt")
    transcript = transcript_path.read_text(encoding="utf-8", errors="replace").strip() if transcript_path.is_file() else ""
    if transcript == "":
        transcript = clean_whisper_output(whisper.stdout or "")
    words = set(re.findall(r"[a-záéíóúüñ]+", transcript.lower()))
    expected = {"por", "favor", "vengo", "auditar", "fuente"}
    overlap = len(words & expected)
    ok = whisper.returncode == 0 and len(transcript) > 5 and overlap >= 2
    return {"ok": ok, "phrase": phrase, "transcript": transcript, "tts_ms": tts_ms, "stt_ms": stt_ms, "stt_model": stt_model.name, "tts_wav_bytes": wav_path.stat().st_size, "overlap": overlap}


def run_autotest(godot: Path, llm: bool) -> dict:
    env = voice_environment()
    if llm:
        env["RP_VOICE_LLM_TEST"] = "1"
    command = [str(godot), "--headless", "--path", str(PROJECT), "--script", "res://tests/voice_spike_autotest.gd"]
    result = subprocess.run(command, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=180)
    output = (result.stdout or "") + (result.stderr or "")
    marker = "VOICE_SPIKE_LLM_OK" if llm else "VOICE_SPIKE_RULES_OK"
    ok = result.returncode == 0 and marker in output
    lines = [line for line in output.splitlines() if line.startswith(("VOICE_SPIKE_", "SCRIPT ERROR", "ERROR:"))]
    return {"ok": ok, "mode": "llm" if llm else "rules", "returncode": result.returncode, "markers": lines[-8:]}


def _fresh_cache_dir(prefix: str) -> Path:
    VOICE_DIR.mkdir(parents=True, exist_ok=True)
    return Path(tempfile.mkdtemp(prefix=prefix, dir=str(VOICE_DIR)))


def _wav_stats(cache_dir: Path) -> tuple[list[int], list[str]]:
    sizes: list[int] = []
    bad: list[str] = []
    for wav in sorted(cache_dir.glob("*.wav")):
        size = wav.stat().st_size
        sizes.append(size)
        if size <= 44:
            bad.append(f"{wav.name}:{size}")
    return sizes, bad


def run_ui_autoplay(godot: Path, use_exe: bool, timeout: float) -> dict:
    env = voice_environment()
    env["RP_VOICE_AUTOPLAY"] = "1"
    env["RP_VOICE_MUTE"] = "1"
    env["RP_VOICE_SCREENSHOT"] = str(ROOT / "builds/reviews/voice_spike_selftest.png")
    env["RP_VOICE_REPORT_DIR"] = str(ROOT / "builds/reviews")
    env["RP_VOICE_TEST_AUDIO_SWITCH"] = "1"
    cache_dir = _fresh_cache_dir("tts_selftest_old_")
    env["RP_TTS_CACHE_DIR"] = str(cache_dir)
    selected_exe = active_exe()
    if use_exe and selected_exe.is_file():
        command = [str(selected_exe), "--", "--voice-spike-legacy"]
        runner = "exe"
    else:
        command = [str(godot), "--path", str(PROJECT), "--scene", "res://scenes/scn_voice_spike.tscn"]
        runner = "godot"
    try:
        result = subprocess.run(command, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout)
        sizes, bad = _wav_stats(cache_dir)
    finally:
        shutil.rmtree(cache_dir, ignore_errors=True)
    output = (result.stdout or "") + (result.stderr or "")
    lines = [line for line in output.splitlines() if line.startswith("VOICE_SPIKE_")]
    tts_ok = len(sizes) >= 1 and not bad
    if not tts_ok:
        lines.append(f"TTS_FRESH_FAIL wavs={len(sizes)} bad={','.join(bad[:4])}")
    ok = result.returncode == 0 and "VOICE_SPIKE_UI_OK" in output and "VOICE_SPIKE_AUDIO_UI_OK" in output and tts_ok
    return {"ok": ok, "runner": runner, "returncode": result.returncode, "markers": lines[-8:], "tts_files": len(sizes), "tts_min_bytes": min(sizes) if sizes else 0}


def run_lab_autoplay(godot: Path, use_exe: bool, timeout: float) -> dict:
    env = voice_environment(force_model=False, prefer_quality_stt=True)
    for key in ("RP_VOICE_MODEL", "RP_LLM_MODEL", "PHASE5_MODEL"):
        env.pop(key, None)
    env["RP_LAB_AUTOPLAY"] = "1"
    env["RP_VOICE_MUTE"] = "1"
    env["RP_LAB_SCREENSHOT"] = str(ROOT / "builds/reviews/voice_lab_selftest.png")
    env["RP_LAB_REPORT_DIR"] = str(ROOT / "builds/reviews")
    cache_dir = _fresh_cache_dir("tts_selftest_lab_")
    env["RP_TTS_CACHE_DIR"] = str(cache_dir)
    selected_exe = active_exe()
    if use_exe and selected_exe.is_file():
        command = [str(selected_exe), "--", "--voice-spike"]
        runner = "exe"
    else:
        command = [str(godot), "--path", str(PROJECT), "--", "--voice-spike"]
        runner = "godot"
    try:
        result = subprocess.run(command, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout)
        sizes, bad = _wav_stats(cache_dir)
    finally:
        shutil.rmtree(cache_dir, ignore_errors=True)
    output = (result.stdout or "") + (result.stderr or "")
    lines = [line for line in output.splitlines() if line.startswith("VOICE_LAB_")]
    tts_ok = len(sizes) >= 3 and not bad
    model_ok = "model=qwen2.5-1.5b-instruct-q4_k_m.gguf" in output
    if not tts_ok:
        lines.append(f"TTS_FRESH_FAIL wavs={len(sizes)} bad={','.join(bad[:4])}")
    if not model_ok:
        lines.append("LAB_MODEL_DEFAULT_FAIL expected=qwen2.5-1.5b-instruct-q4_k_m.gguf")
    ok = result.returncode == 0 and "VOICE_LAB_UI_OK" in output and "tts_verified=3" in output and tts_ok and model_ok
    return {"ok": ok, "runner": runner, "returncode": result.returncode, "markers": lines[-8:], "tts_files": len(sizes), "tts_min_bytes": min(sizes) if sizes else 0}


def run_hardware_mode(godot: Path, mode_env: str, marker_ok: str, marker_fail: str, timeout: float) -> dict:
    env = voice_environment()
    env[mode_env] = "1"
    selected_exe = active_exe()
    if selected_exe.is_file():
        command = [str(selected_exe), "--", "--voice-spike-legacy"]
        runner = selected_exe.name
    else:
        command = [str(godot), "--path", str(PROJECT), "--scene", "res://scenes/scn_voice_spike.tscn"]
        runner = "godot"
    result = subprocess.run(command, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout)
    output = (result.stdout or "") + (result.stderr or "")
    markers = [line for line in output.splitlines() if line.startswith("VOICE_SPIKE_")]
    ok = result.returncode == 0 and marker_ok in output and marker_fail not in output
    if not ok:
        markers = [line for line in output.splitlines() if marker_fail in line or "WASAPI" in line or "ERROR" in line][-6:] + markers[-4:]
    return {"ok": ok, "runner": runner, "returncode": result.returncode, "markers": markers[-8:]}



def bring_window_to_front(process: subprocess.Popen, timeout: float = 8.0) -> dict:
    """Intenta restaurar y activar la ventana recién lanzada (Windows)."""
    if os.name != "nt":
        return {"focused": False, "reason": "non_windows"}
    import ctypes
    from ctypes import wintypes

    user32 = ctypes.windll.user32
    kernel32 = ctypes.windll.kernel32
    user32.IsWindowVisible.argtypes = [wintypes.HWND]
    user32.IsWindowVisible.restype = wintypes.BOOL
    user32.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.DWORD)]
    user32.GetWindowThreadProcessId.restype = wintypes.DWORD
    user32.ShowWindow.argtypes = [wintypes.HWND, ctypes.c_int]
    user32.ShowWindow.restype = wintypes.BOOL
    user32.BringWindowToTop.argtypes = [wintypes.HWND]
    user32.BringWindowToTop.restype = wintypes.BOOL
    user32.SetForegroundWindow.argtypes = [wintypes.HWND]
    user32.SetForegroundWindow.restype = wintypes.BOOL
    user32.GetForegroundWindow.restype = wintypes.HWND
    user32.AttachThreadInput.argtypes = [wintypes.DWORD, wintypes.DWORD, wintypes.BOOL]
    user32.AttachThreadInput.restype = wintypes.BOOL
    kernel32.GetCurrentThreadId.restype = wintypes.DWORD
    try:
        user32.AllowSetForegroundWindow.argtypes = [wintypes.DWORD]
        user32.AllowSetForegroundWindow.restype = wintypes.BOOL
    except AttributeError:
        pass

    found: list[int] = []

    def callback(hwnd, _lparam):
        pid = wintypes.DWORD()
        user32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
        if pid.value == process.pid and user32.IsWindowVisible(hwnd):
            found.append(int(hwnd))
            return False
        return True

    enum_proc = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)(callback)
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline and not found and process.poll() is None:
        user32.EnumWindows(enum_proc, 0)
        if not found:
            time.sleep(0.12)
    if not found:
        return {"focused": False, "reason": "window_not_found"}
    hwnd = wintypes.HWND(found[0])
    try:
        user32.AllowSetForegroundWindow(0xFFFFFFFF)
    except Exception:
        pass
    user32.ShowWindow(hwnd, 9)  # SW_RESTORE
    user32.BringWindowToTop(hwnd)
    user32.SetForegroundWindow(hwnd)
    if user32.GetForegroundWindow() != hwnd:
        fg = user32.GetForegroundWindow()
        fg_pid = wintypes.DWORD()
        fg_thread = user32.GetWindowThreadProcessId(fg, ctypes.byref(fg_pid)) if fg else 0
        cur_thread = kernel32.GetCurrentThreadId()
        if fg_thread and fg_thread != cur_thread:
            user32.AttachThreadInput(cur_thread, fg_thread, True)
            user32.ShowWindow(hwnd, 9)
            user32.BringWindowToTop(hwnd)
            user32.SetForegroundWindow(hwnd)
            user32.AttachThreadInput(cur_thread, fg_thread, False)
        if user32.GetForegroundWindow() != hwnd:
            try:
                user32.SwitchToThisWindow.argtypes = [wintypes.HWND, wintypes.BOOL]
                user32.SwitchToThisWindow(hwnd, True)
            except Exception:
                pass
    if user32.GetForegroundWindow() != hwnd:
        try:
            script = f"$sh=New-Object -ComObject WScript.Shell; if ($sh.AppActivate({process.pid})) {{ exit 0 }} else {{ exit 1 }}"
            activated = subprocess.run(["powershell.exe", "-NoProfile", "-Command", script], capture_output=True, text=True, timeout=6)
            if activated.returncode == 0:
                time.sleep(0.2)
        except Exception:
            pass
    return {"focused": int(user32.GetForegroundWindow() or 0) == found[0], "hwnd": found[0], "pid": process.pid}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--install-voice", action="store_true")
    parser.add_argument("--play", action="store_true")
    parser.add_argument("--selftest", action="store_true")
    parser.add_argument("--skip-llm", action="store_true")
    parser.add_argument("--skip-ui", action="store_true")
    parser.add_argument("--skip-hardware", action="store_true", help="No ejecutar captura/PTT con micrófono real")
    parser.add_argument("--use-exe", action="store_true", help="Probar el .exe exportado (si existe) para la UI")
    parser.add_argument("--godot", type=Path, default=DEFAULT_GODOT)
    parser.add_argument("--ui-timeout", type=float, default=150.0)
    args = parser.parse_args()
    if args.install_voice:
        return install_voice()
    if args.play:
        env = voice_environment(force_model=False, prefer_quality_stt=True)
        selected_exe = active_exe()
        startupinfo = None
        if os.name == "nt":
            startupinfo = subprocess.STARTUPINFO()
            startupinfo.dwFlags |= subprocess.STARTF_USESHOWWINDOW
            startupinfo.wShowWindow = 1  # SW_SHOWNORMAL
        if selected_exe.is_file():
            command = [str(selected_exe), "--", "--voice-spike"]
            cwd = str(selected_exe.parent)
            label = f"exe={selected_exe}"
        else:
            command = [str(args.godot), "--path", str(PROJECT), "--scene", "res://scenes/scn_voice_lab.tscn"]
            cwd = str(ROOT)
            label = "godot_proyecto"
        process = subprocess.Popen(command, env=env, cwd=cwd, startupinfo=startupinfo)
        focus = bring_window_to_front(process)
        print(f"VOICE_SPIKE_PLAY {label} pid={process.pid} focus={focus.get('focused')}")
        return 0
    if not args.selftest:
        parser.print_help()
        return 2
    if not args.godot.is_file() and not (args.use_exe and active_exe().is_file()):
        print("VOICE_SELFTEST_FAIL godot_no_encontrado")
        return 1
    report: dict = {"timestamp": time.strftime("%Y-%m-%dT%H:%M:%S"), "voice_deps_missing": exists_voice_deps()}
    if report["voice_deps_missing"]:
        print("VOICE_SELFTEST_FAIL missing_voice_deps=" + ",".join(report["voice_deps_missing"]))
        return 1
    report["rules"] = run_autotest(args.godot, llm=False)
    print(f"VOICE_SELFTEST rules={report['rules']['ok']} markers={report['rules']['markers']}")
    if not args.skip_llm:
        report["llm"] = run_autotest(args.godot, llm=True)
        print(f"VOICE_SELFTEST llm={report['llm']['ok']} markers={report['llm']['markers']}")
    report["audio_loop"] = audio_loop_test()
    print(f"VOICE_SELFTEST audio_loop={report['audio_loop']['ok']} tts_ms={report['audio_loop'].get('tts_ms')} stt_ms={report['audio_loop'].get('stt_ms')} transcript={report['audio_loop'].get('transcript', '')[:120]}")
    if not args.skip_ui:
        report["ui"] = run_ui_autoplay(args.godot, args.use_exe, args.ui_timeout)
        print(f"VOICE_SELFTEST ui={report['ui']['ok']} runner={report['ui']['runner']} tts_files={report['ui'].get('tts_files', 0)} markers={report['ui']['markers']}")
        report["lab_ui"] = run_lab_autoplay(args.godot, args.use_exe, args.ui_timeout)
        print(f"VOICE_SELFTEST lab_ui={report['lab_ui']['ok']} runner={report['lab_ui']['runner']} tts_files={report['lab_ui'].get('tts_files', 0)} markers={report['lab_ui']['markers']}")
    if not args.skip_hardware:
        report["switch_capture"] = run_hardware_mode(args.godot, "RP_VOICE_SWITCH_CAPTURE_TEST", "VOICE_SPIKE_SWITCH_CAPTURE_OK", "VOICE_SPIKE_SWITCH_CAPTURE_FAIL", 90.0)
        print(f"VOICE_SELFTEST switch_capture={report['switch_capture']['ok']} runner={report['switch_capture']['runner']} markers={report['switch_capture']['markers']}")
        report["ptt_flow"] = run_hardware_mode(args.godot, "RP_VOICE_PTT_FLOW_TEST", "VOICE_SPIKE_PTT_FLOW_OK", "VOICE_SPIKE_PTT_FLOW_FAIL", 60.0)
        print(f"VOICE_SELFTEST ptt_flow={report['ptt_flow']['ok']} runner={report['ptt_flow']['runner']} markers={report['ptt_flow']['markers']}")
    checks = [report["rules"]["ok"], report["audio_loop"]["ok"]]
    if "llm" in report:
        checks.append(report["llm"]["ok"])
    if "ui" in report:
        checks.append(report["ui"]["ok"])
    if "lab_ui" in report:
        checks.append(report["lab_ui"]["ok"])
    for key in ("switch_capture", "ptt_flow"):
        if key in report:
            checks.append(report[key]["ok"])
    ok = all(checks)
    report["ok"] = ok
    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    if not ok:
        print("VOICE_SELFTEST_FAIL report=" + str(REPORT.relative_to(ROOT)))
        return 1
    print("VOICE_SELFTEST_OK report=" + str(REPORT.relative_to(ROOT)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
