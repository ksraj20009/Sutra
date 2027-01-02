#!/usr/bin/env bash
# Honest live benchmark: Sutra v8.0.0 static ELF64 AI-agent sandbox vs Python 3
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SUTRA="$ROOT/sutra"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

"$SUTRA" < "$ROOT/apps/15_ai_agent_sandbox.sutra" > "$TMP/agent_bin"
chmod +x "$TMP/agent_bin"
BIN_BYTES="$(wc -c < "$TMP/agent_bin" | tr -d ' ')"
"$TMP/agent_bin"

echo ""
echo "=== Live Cold-Start & Size Benchmark (20 runs each) ==="
python3 - "$TMP/agent_bin" "$BIN_BYTES" "$SUTRA" << 'PY'
import subprocess, sys, time

bin_path, bin_bytes, sutra = sys.argv[1], int(sys.argv[2]), sys.argv[3]
N = 20

t0 = time.perf_counter()
for _ in range(N):
    subprocess.run([bin_path], stdout=subprocess.DEVNULL, check=True)
sutra_ms = (time.perf_counter() - t0) * 1000.0 / N

t0 = time.perf_counter()
for _ in range(N):
    subprocess.run([sys.executable, "-c", "print(110+10)"], stdout=subprocess.DEVNULL, check=True)
py_ms = (time.perf_counter() - t0) * 1000.0 / N

print(f"Sutra native binary size : {bin_bytes:,} bytes (~{bin_bytes/1024:.1f} KB, 0 shared libs)")
print(f"Sutra avg cold-start     : {sutra_ms:.2f} ms ({N} runs, host-measured)")
print(f"Python 3 avg cold-start  : {py_ms:.2f} ms ({N} runs, host-measured)")
if sutra_ms > 0:
    print(f"Speedup vs Python 3      : {py_ms / sutra_ms:.1f}x faster cold-start")
print("Docker container ref     : ~100-500+ ms cold-start / tens-to-hundreds MB image (external reference, not run here)")

# Verify compile-time syscall blocking on untrusted AI-generated code
blocked = {
    "file write": 'write "steal" to file "/etc/passwd"\n',
    "net fetch": 'fetch "127.0.0.1" port 80 path "/" into buf\n',
    "subprocess": 'shared text out size 64\nrun "id" into out\n',
    "deny override": 'allow file "x.txt"\ndeny file "x.txt"\nwrite "bad" to file "x.txt"\n',
}
print("")
print("=== Compile-Time Capability Blocking ===")
for label, code in blocked.items():
    r = subprocess.run([sutra], input=code, text=True, capture_output=True)
    status = "BLOCKED" if (r.returncode != 0 and "BLOCKED:" in r.stderr) else f"UNEXPECTED({r.returncode})"
    print(f"  {label:14s}: {status}")
PY
