#!/usr/bin/env bash
# ==============================================================================
# NOMADZ-0 AUTOMATED LAUNCHER & ORCHESTRATOR
# Target: Godot 4.8 CLI on Termux Substrate (ARM64)
# ==============================================================================
set -euo pipefail

if [ -d "/sdcard/WORMHOLE/NOMADZ-0" ]; then
    PROJECT_DIR="/sdcard/WORMHOLE/NOMADZ-0"
elif [ -d "/storage/emulated/0/WORMHOLE/NOMADZ-0" ]; then
    PROJECT_DIR="/storage/emulated/0/WORMHOLE/NOMADZ-0"
else
    PROJECT_DIR="${HOME}/WORMHOLE/NOMADZ-0"
fi

export PATH="${HOME}/.local/bin:${PATH}"
GODOT_CMD="godot"
PID_FILE="${HOME}/.nomadz_engine.pid"
LOG_FILE="${HOME}/nomadz_launch.log"

MODE="${1:-headless}"
shift || true

# Ensure termux wake lock if available
if command -v termux-wake-lock >/dev/null 2>&1; then
    termux-wake-lock 2>/dev/null || true
fi

case "${MODE}" in
    status)
        if [ -f "${PID_FILE}" ] && kill -0 "$(cat "${PID_FILE}")" 2>/dev/null; then
            echo "[+] NOMADZ-0 is RUNNING (PID: $(cat "${PID_FILE}"))"
            exit 0
        else
            echo "[-] NOMADZ-0 is NOT running."
            rm -f "${PID_FILE}" 2>/dev/null || true
            exit 1
        fi
        ;;

    stop)
        if [ -f "${PID_FILE}" ]; then
            PID=$(cat "${PID_FILE}")
            echo "[*] Stopping NOMADZ-0 (PID: ${PID})..."
            kill "${PID}" 2>/dev/null || true
            sleep 1
            if kill -0 "${PID}" 2>/dev/null; then
                kill -9 "${PID}" 2>/dev/null || true
            fi
            rm -f "${PID_FILE}"
            echo "[+] NOMADZ-0 stopped."
        else
            echo "[-] No PID file found. Terminating any Godot processes..."
            pkill -f "Godot_v4.8" 2>/dev/null || true
        fi
        exit 0
        ;;

    daemon)
        if [ -f "${PID_FILE}" ] && kill -0 "$(cat "${PID_FILE}")" 2>/dev/null; then
            echo "[!] NOMADZ-0 is ALREADY running (PID: $(cat "${PID_FILE}"))."
            exit 0
        fi
        echo "[*] Starting NOMADZ-0 engine in low-power background daemon mode (15 FPS cap)..."
        setsid nohup "${GODOT_CMD}" --headless --fixed-fps 15 --low-processor-usage-mode --path "${PROJECT_DIR}" "$@" </dev/null >> "${LOG_FILE}" 2>&1 &
        NOMADZ_PID=$!
        echo "${NOMADZ_PID}" > "${PID_FILE}"
        sleep 4
        if kill -0 "${NOMADZ_PID}" 2>/dev/null; then
            echo "[+] NOMADZ-0 daemon launched successfully (PID: ${NOMADZ_PID})."
            echo "[+] Log stream: ${LOG_FILE}"
        else
            echo "[-] Failed to start daemon. Checking log output:"
            tail -n 20 "${LOG_FILE}" 2>/dev/null || true
            exit 1
        fi
        ;;

    train-burst)
        echo "[*] Running NOMADZ-0 Autonomous Training & Multi-World Telemetry Burst (120 frames)..."
        "${GODOT_CMD}" --headless --path "${PROJECT_DIR}" res://scenes/world/WorldMaster.tscn --quit-after 120 >> "${LOG_FILE}" 2>&1
        echo "[+] Autonomous training burst completed and cleanly stopped."
        ;;

    gui)
        echo "[*] Launching NOMADZ-0 in GUI mode..."
        export DISPLAY="${DISPLAY:-:0}"
        exec "${GODOT_CMD}" --path "${PROJECT_DIR}" "$@"
        ;;

    test)
        echo "[*] Running NOMADZ-0 headless verification test..."
        "${GODOT_CMD}" --headless --path "${PROJECT_DIR}" --quit-after 30 2>&1
        echo "[+] NOMADZ-0 engine verification test PASSED (exit code 0)."
        ;;

    headless|*)
        echo "[*] Launching NOMADZ-0 in Headless mode..."
        exec "${GODOT_CMD}" --headless --path "${PROJECT_DIR}" "$@"
        ;;
esac
