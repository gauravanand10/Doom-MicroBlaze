#!/usr/bin/env python3
"""Play the KC705 DOOM firmware in QEMU and take screenshots with the Z key.

Runs the BOARD=qemu ELF (same firmware source as the board, different
address header) on QEMU's little-endian MicroBlaze, types keys into the
emulated UART exactly like a player at the serial console, and presses Z at
scripted moments. The UART log is converted to PNGs by frames_from_log.py.

Usage: tools/capture_qemu_screenshots.py sw/build/qemu/doom_qemu.elf outdir
"""
import os, subprocess, sys, threading, time

elf, outdir = sys.argv[1], sys.argv[2]
os.makedirs(outdir, exist_ok=True)
log_path = os.path.join(outdir, "uart.log")
log = open(log_path, "wb")
buf = bytearray()
lock = threading.Lock()

proc = subprocess.Popen(
    ["qemu-system-microblazeel", "-M", "petalogix-ml605", "-m", "256", "-display", "none",
     "-serial", "stdio", "-monitor", "none", "-no-reboot", "-kernel", elf],
    stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, bufsize=0)

def reader():
    while True:
        b = proc.stdout.read(4096)
        if not b:
            return
        with lock:
            buf.extend(b)
        log.write(b)
        log.flush()
threading.Thread(target=reader, daemon=True).start()

def wait_for(text, timeout=120):
    t0 = time.time()
    while time.time() - t0 < timeout:
        with lock:
            if text.encode() in buf:
                return
        time.sleep(0.05)
    raise SystemExit(f"timeout waiting for {text!r}")

def send(keys, gap=0.0):
    for k in keys:
        proc.stdin.write(k.encode("latin-1"))
        proc.stdin.flush()
        if gap:
            time.sleep(gap)

shots = 0
def shot(name):
    global shots
    with lock:
        del buf[:]
    send("z")
    wait_for("SHOT done", 60)
    print(f"shot {shots}: {name}", flush=True)
    shots += 1

def hold(key, seconds, rate=0.05):
    t0 = time.time()
    while time.time() - t0 < seconds:
        send(key)
        time.sleep(rate)

wait_for("for the timedemo benchmark")
send("p")
wait_for("Auto-scaling factor")
time.sleep(2.0); shot("title screen")
send("\x1b"); time.sleep(1.0); shot("main menu")
send("\r"); time.sleep(0.8); shot("episode select")
send("\r"); time.sleep(0.8); shot("skill select")
send("\r"); time.sleep(3.0); shot("E1M1 start")
hold("w", 1.5); shot("E1M1 walking")
hold("d", 0.5); hold("w", 1.0); shot("E1M1 corridor")
send("\t"); time.sleep(0.8); shot("automap"); send("\t"); time.sleep(0.5)
hold("a", 0.9); hold("w", 2.0); shot("E1M1 exploring")
hold("f", 0.4, 0.04); shot("firing")
hold("w", 2.5); hold("d", 0.7); shot("E1M1 room")
hold("w", 2.0); send(" "); time.sleep(1.0); shot("door")
send("\x1b"); time.sleep(0.8); shot("in-game menu"); send("\x1b"); time.sleep(0.5)
proc.kill()
log.close()
print(f"{shots} screenshots in {log_path}")
