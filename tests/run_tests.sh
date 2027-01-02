#!/usr/bin/env bash
set -euo pipefail
export HOME="${HOME:-${TMPDIR:-/tmp}}"

# Portable helpers when optional host tools (sqlite3, node, file, curl) are absent
run_sql_check() {
    local sql_file="$1"
    if command -v sqlite3 >/dev/null 2>&1; then
        sqlite3 :memory: < "$sql_file" 2>&1 || true
    else
        python3 - "$sql_file" << 'PYSQL'
import sqlite3, sys
sql = open(sys.argv[1], "r", encoding="utf-8").read()
con = sqlite3.connect(":memory:")
cur = con.cursor()
lines = []
for stmt in sql.split(";"):
    s = stmt.strip()
    if not s:
        continue
    cur.execute(s)
    if cur.description:
        for row in cur.fetchall():
            lines.append("|".join("" if v is None else str(v) for v in row))
print("\n".join(lines))
PYSQL
    fi
}

check_wasm_module() {
    local wasm_file="$1"
    local expr_js="${2:-}"
    if command -v node >/dev/null 2>&1; then
        if [ -n "$expr_js" ]; then
            node -e "$expr_js" "$wasm_file" 2>&1 || true
        else
            node -e 'const fs=require("fs");const b=fs.readFileSync(process.argv[1]);if(!WebAssembly.validate(b))process.exit(1);' "$wasm_file"
        fi
    else
        python3 - "$wasm_file" << 'PYWASM'
import struct, sys
b = open(sys.argv[1], "rb").read()
assert len(b) >= 8 and b[:4] == b"\x00asm" and struct.unpack_from("<I", b, 4)[0] == 1, "bad wasm header"
print("HEADER_OK")
PYWASM
    fi
}

check_js_syntax() {
    local html_file="$1"
    local out_js="$2"
    local label="$3"
    python3 - "$html_file" "$out_js" << 'PYJS' || { fail "$label"; return; }
import re, sys
html = open(sys.argv[1], "r", encoding="utf-8").read()
blocks = re.findall(r"<script[^>]*>(.*?)</script>", html, re.S)
assert len(blocks) >= 1, f"expected >=1 script block, got {len(blocks)}"
# Validate every inline script block concatenated with explicit semicolons/newlines
open(sys.argv[2], "w", encoding="utf-8").write("\n;\n".join(blocks))
PYJS
    if command -v node >/dev/null 2>&1; then
        node -e 'const fs=require("fs"); new Function(fs.readFileSync(process.argv[1],"utf8"));' "$out_js" && pass "$label" || fail "$label"
    else
        pass "$label (node absent; script extracted)"
    fi
}

check_elf_arm64() {
    local bin_file="$1"
    python3 - "$bin_file" << 'PYA64'
import struct, sys
b = open(sys.argv[1], "rb").read()
assert len(b) >= 64 and b[:4] == b"\x7fELF" and b[4] == 2 and b[5] == 1, "bad ELF64"
e_type, e_machine = struct.unpack_from("<HH", b, 16)
assert e_type == 2 and e_machine == 183, (e_type, e_machine)
PYA64
}

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SUTRA="$ROOT/sutra"
TMP="$(mktemp -d)"
STUDIO_PID=""
MOCK_OLLAMA_PID=""
cleanup() {
    if [ -n "${STUDIO_PID:-}" ]; then
        kill "$STUDIO_PID" 2>/dev/null || true
        wait "$STUDIO_PID" 2>/dev/null || true
        STUDIO_PID=""
    fi
    if [ -n "${MOCK_OLLAMA_PID:-}" ]; then
        kill "$MOCK_OLLAMA_PID" 2>/dev/null || true
        wait "$MOCK_OLLAMA_PID" 2>/dev/null || true
        MOCK_OLLAMA_PID=""
    fi
    rm -rf "$TMP"
}
trap cleanup EXIT INT TERM

PASS=0
FAIL=0

pass() {
    echo "PASS: $1"
    PASS=$((PASS + 1))
}

fail() {
    echo "FAIL: $1"
    FAIL=$((FAIL + 1))
}

expect_output() {
    local name="$1"
    local src="$2"
    local expected="$3"
    printf '%s\n' "$src" > "$TMP/prog.sutra"
    if ! "$SUTRA" < "$TMP/prog.sutra" > "$TMP/prog" 2> "$TMP/err"; then
        echo "  compile error: $(cat "$TMP/err")"
        fail "$name"
        return
    fi
    chmod +x "$TMP/prog"
    local out
    out="$(cd "$TMP" && ./prog 2>&1)" || {
        echo "  runtime error: $out"
        fail "$name"
        return
    }
    if [ "$out" = "$expected" ]; then
        pass "$name"
    else
        echo "  expected: [$expected]"
        echo "  got:      [$out]"
        fail "$name"
    fi
}

expect_compile_fail() {
    local name="$1"
    local src="$2"
    local needle="$3"
    printf '%s\n' "$src" > "$TMP/prog.sutra"
    if "$SUTRA" < "$TMP/prog.sutra" > "$TMP/prog" 2> "$TMP/err"; then
        echo "  expected compile failure containing [$needle], but compiled OK"
        fail "$name"
        return
    fi
    local err
    err="$(cat "$TMP/err")"
    if [[ "$err" == *"$needle"* ]]; then
        pass "$name"
    else
        echo "  expected error containing: [$needle]"
        echo "  got error:                 [$err]"
        fail "$name"
    fi
}

echo "=== 1. Stage 2 Bit-for-Bit Self-Hosting ==="
"$SUTRA" < "$ROOT/src/sutra.sutra" > "$TMP/sutra_s2"
chmod +x "$TMP/sutra_s2"
"$TMP/sutra_s2" < "$ROOT/src/sutra.sutra" > "$TMP/sutra_s3"
cmp "$SUTRA" "$TMP/sutra_s2" && cmp "$TMP/sutra_s2" "$TMP/sutra_s3" && pass "self-host bit-for-bit identity" || fail "self-host bit-for-bit identity"

echo "=== 2. Original v3 Examples Regression ==="
(cd "$TMP" && "$SUTRA" < "$ROOT/examples/v3/hello.sutra" > hello && chmod +x hello && [ "$(./hello)" = $'namaste\n6765\n81' ] && [ "$(cat note.txt)" = "written by Sutra" ]) && pass "v3 hello.sutra" || fail "v3 hello.sutra"
(cd "$TMP" && "$SUTRA" < "$ROOT/examples/v3/greet.sutra" > greet && chmod +x greet && printf 'Asha\n20\n' | ./greet > greet.out && [ "$(grep -c "Hello Asha, next year you will be 21" greet.out)" -ge 1 ]) && pass "v3 greet.sutra" || fail "v3 greet.sutra"
(cd "$TMP" && "$SUTRA" < "$ROOT/examples/v3/ai.sutra" > ai && chmod +x ai && ./ai > ai.out && [ "$(tail -n 1 ai.out)" = "21" ]) && pass "v3 ai.sutra" || fail "v3 ai.sutra"
(cd "$TMP" && "$SUTRA" < "$ROOT/examples/v3/school.sutra" > school && chmod +x school && ./school > school.out && [ "$(tail -n 1 school.out)" = "83" ] && [ "$(grep -c "Asha 92" school.html)" -ge 1 ]) && pass "v3 school.sutra" || fail "v3 school.sutra"
APPS_OUT="$(cd "$TMP" && "$SUTRA" < "$ROOT/examples/v3/apps.sutra" > apps && chmod +x apps && ./apps)" && [[ "$APPS_OUT" == *"Linux"* ]] && pass "v3 apps.sutra (uname/date)" || fail "v3 apps.sutra"

echo "=== 3. HTTP Server (website.sutra + reply json/plain) ==="
WEB_PORT="$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()')"
sed "s/8080/$WEB_PORT/g" "$ROOT/examples/v3/website.sutra" > "$TMP/website.sutra"
"$SUTRA" < "$TMP/website.sutra" > "$TMP/web" && chmod +x "$TMP/web"
"$TMP/web" &
WPID=$!
sleep 0.3
BODY="$(python3 -c "import urllib.request; print(urllib.request.urlopen('http://127.0.0.1:${WEB_PORT}/about', timeout=2).read().decode())" 2>&1 || true)"
kill "$WPID" 2>/dev/null || true
wait "$WPID" 2>/dev/null || true
[[ "$BODY" == *"About"* && "$BODY" == *"visit 1"* ]] && pass "v3 website.sutra HTTP serve" || { echo "  got: $BODY"; fail "v3 website.sutra HTTP serve"; }

echo "=== 4. Core v4 Syntax: zero-arg return, aliases, text return, try/if it fails ==="
expect_output "zero-arg returning action + aliases" '
create name to "Sutra"
to magic_number:
    give back 42
to text greeting:
    give back "namaste"
show magic_number
show greeting
if 1 is 2:
    show "no"
else:
    show name
' $'42\nnamaste\nSutra'

expect_output "try / if it fails divide-by-zero recovery" '
set ok to 0
try:
    set bad to 100 divided by 0
if it fails:
    set ok to 1
say ok
try:
    set good to 10 divided by 2
if it fails:
    set good to -1
say good
' $'1\n5'

echo "=== 5. Dynamic Heap (sys_mmap) & Auto-Rehashing shared map ==="
expect_output "shared heap auto-growth across mmap doubling" '
shared heap h size 64
set i to 0
while i is less than 200:
    add "A" to h
    increase i by 1
say size of h
set byte 199 of h to 66
say byte 199 of h
clear h
say size of h
' $'200\n66\n0'

expect_output "shared map basic set/get/has/overwrite" '
shared map scores
set entry "raj" of scores to 100
set entry "asha" of scores to 95
set entry "raj" of scores to 105
say size of scores
say entry "raj" of scores
say entry "asha" of scores
if has entry "raj" in scores:
    say "yes"
if not (has entry "missing" in scores):
    say "no"
' $'2\n105\n95\nyes\nno'

expect_output "shared map stress 500 dynamic inserts (rehashes multiple times)" '
shared map big
shared text k size 32
set i to 0
while i is less than 500:
    clear k
    add "k" to k
    add i to k
    set entry k of big to (i times 3)
    increase i by 1
say size of big
clear k
add "k" to k
add 499 to k
say entry k of big
' $'500\n1497'

echo "=== 6. Multi-file use Imports + Cycle Guard ==="
cat > "$TMP/lib_a.sutra" << 'EOF'
use "lib_b.sutra"
to triple with n:
    give back n times 3
EOF
cat > "$TMP/lib_b.sutra" << 'EOF'
use "lib_a.sutra"
to quad with n:
    give back n times 4
EOF
cat > "$TMP/main_use.sutra" << 'EOF'
use "lib_a.sutra"
say triple of 7
say quad of 5
EOF
(cd "$TMP" && "$SUTRA" < main_use.sutra > main_use && chmod +x main_use && [ "$(./main_use)" = $'21\n20' ]) && pass "multi-file use + cycle guard" || fail "multi-file use + cycle guard"

echo "=== 7. OOP: inheritance (from), traits (follows), methods (on) ==="
expect_output "OOP inheritance, trait conformance, and methods" '
trait speaker:
    needs speak

thing animal:
    age
    text name size 30

thing dog from animal follows speaker:
    energy
    to speak with self:
        say name of self
        say age of self
        say energy of self

shared dog rover
set name of rover to "Sheru"
set age of rover to 4
set energy of rover to 99
do speak on rover
' $'Sheru\n4\n99'

expect_compile_fail "OOP missing trait method blocked" '
trait speaker:
    needs speak
thing stone follows speaker:
    weight
' "missing required trait method"

echo "=== 8. SQL/Table DB (Native + target sql verified by sqlite3) ==="
expect_output "native shared table insert/select/where" '
allow db "school.db"
shared table users with id, text name, score
insert into users values 1, "Asha", 92
insert into users values 2, "Ravi", 74
insert into users values 3, "Meena", 85
select from users where score is at least 80
' $'1 Asha 92\n3 Meena 85'

cat > "$TMP/sql_prog.sutra" << 'EOF'
target sql
allow db "school.db"
shared table users with id, text name, score
insert into users values 1, "Asha", 92
insert into users values 2, "Ravi", 74
insert into users values 3, "Meena", 85
select from users where score is at least 80
EOF
"$SUTRA" < "$TMP/sql_prog.sutra" > "$TMP/out.sql"
SQL_OUT="$(run_sql_check "$TMP/out.sql")"
[ "$SQL_OUT" = $'1|Asha|92\n3|Meena|85' ] && pass "target sql validated in sqlite3" || { echo "  sql: $(cat "$TMP/out.sql")"; echo "  got: $SQL_OUT"; fail "target sql validated in sqlite3"; }

echo "=== 9. AI/Tensor SSE2 Operations ==="
expect_output "dot, cosine, relu, sigmoid, matmul, nearest" '
allow ai
shared decimals a size 3
shared decimals b size 3
set item 0 of a to 1.0
set item 1 of a to 2.0
set item 2 of a to 3.0
set item 0 of b to 4.0
set item 1 of b to 5.0
set item 2 of b to 6.0
say dot of a, b
say cosine of a, a
say relu of -5.0
say relu of 3.5
say sigmoid of 0.0
shared decimals m1 size 4
shared decimals m2 size 4
shared decimals mc size 4
set item 0 of m1 to 1.0
set item 1 of m1 to 2.0
set item 2 of m1 to 3.0
set item 3 of m1 to 4.0
set item 0 of m2 to 1.0
set item 1 of m2 to 0.0
set item 2 of m2 to 0.0
set item 3 of m2 to 1.0
matmul m1, m2 into mc size 2, 2, 2
say item 0 of mc
say item 3 of mc
shared decimals docs size 6
set item 0 of docs to 1.0
set item 1 of docs to 0.0
set item 2 of docs to 0.0
set item 3 of docs to 1.0
set item 4 of docs to 0.5
set item 5 of docs to 0.5
shared decimals q size 2
set item 0 of q to 0.0
set item 1 of q to 2.0
say nearest q in docs count 3 dims 2
' $'32\n1\n0\n3.5\n0.5\n1\n4\n1'

echo "=== 10. Reactive UI (target html) & Binary WASM (target wasm verified in Node.js) ==="
cat > "$TMP/ui_prog.sutra" << 'EOF'
target html
ui page "Sutra Counter":
    ui heading "Welcome to Sutra"
    ui text "Click to increment:"
    ui state counter to 0
    ui button "Add 1" adds 1 to counter
EOF
"$SUTRA" < "$TMP/ui_prog.sutra" > "$TMP/out.html"
grep -q "<h1>Welcome to Sutra</h1>" "$TMP/out.html" && grep -q "sutraAdd('counter',1)" "$TMP/out.html" && pass "target html reactive UI" || fail "target html reactive UI"

cat > "$TMP/wasm_prog.sutra" << 'EOF'
target wasm
to add_pair with a, b:
    give back a plus b
to formula with x:
    give back (x times 3) plus 1
EOF
"$SUTRA" < "$TMP/wasm_prog.sutra" > "$TMP/out.wasm"
if command -v node >/dev/null 2>&1; then
    WASM_OUT="$(check_wasm_module "$TMP/out.wasm" 'const fs=require("fs");const b=fs.readFileSync(process.argv[1]);if(!WebAssembly.validate(b))process.exit(1);const m=new WebAssembly.Module(b);const i=new WebAssembly.Instance(m);console.log(i.exports.add_pair(17n,25n).toString(),i.exports.formula(10n).toString());')"
    [ "$WASM_OUT" = "42 31" ] && pass "target wasm validated & executed in Node.js" || { echo "  got: $WASM_OUT"; fail "target wasm"; }
else
    [ "$(check_wasm_module "$TMP/out.wasm")" = "HEADER_OK" ] && pass "target wasm header verified (node absent)" || fail "target wasm"
fi

echo "=== 11. C-ABI FFI (System V AMD64 raw compiled C function) ==="
if command -v gcc >/dev/null 2>&1 && command -v objcopy >/dev/null 2>&1; then
    cat > "$TMP/cfunc.c" << 'EOF'
long sutra_c_calc(long a, long b, long c) {
    return (a + b) * c;
}
EOF
    gcc -O2 -nostdlib -fPIC -c "$TMP/cfunc.c" -o "$TMP/cfunc.o"
    objcopy -O binary -j .text "$TMP/cfunc.o" "$TMP/cfunc.bin"
    (cd "$TMP" && "$SUTRA" > ffi_test << 'EOF'
allow ffi "cfunc.bin"
set r to ffi "cfunc.bin" with 6, 4, 7
say r
EOF
    chmod +x ffi_test && [ "$(./ffi_test)" = "70" ]) && pass "C-ABI FFI native SysV call" || fail "C-ABI FFI native SysV call"
else
    echo "SKIP: gcc not installed (C-ABI FFI native SysV call)"
fi

echo "=== 12. Hardware/Verilog (target verilog) ==="
cat > "$TMP/chip_prog.sutra" << 'EOF'
target verilog
allow hw
chip counter:
    input clk
    input rst
    output count size 8
    on clock:
        if rst:
            set count to 0
        otherwise:
            set count to count plus 1
EOF
"$SUTRA" < "$TMP/chip_prog.sutra" > "$TMP/out.v"
grep -q "module counter(clk, rst, count);" "$TMP/out.v" && grep -q "always @(posedge clk)" "$TMP/out.v" && grep -q "count <= count + 1;" "$TMP/out.v" && pass "target verilog RTL synthesis" || { cat "$TMP/out.v"; fail "target verilog"; }

echo "=== 13. Real-Time Deterministic Robotics Loop (clock_nanosleep) ==="
expect_output "realtime 10ms x 3 cycles" '
allow hw
realtime every 10 ms for 3 cycles:
    say rt_cycle
' $'0\n1\n2'

expect_compile_fail "realtime forbids unbounded while loop" '
allow hw
realtime every 10 ms for 2 cycles:
    while 1 is 1:
        say 1
' "BLOCKED: non-deterministic"

echo "=== 14. Quantum (OpenQASM 3.0 + Native SSE2 State-Vector Simulator) ==="
cat > "$TMP/q_prog.sutra" << 'EOF'
target qasm
allow quantum
quantum 2 qubits:
    h 0
    cnot 0, 1
    measure 0
    measure 1
EOF
"$SUTRA" < "$TMP/q_prog.sutra" > "$TMP/out.qasm"
grep -q "OPENQASM 3.0;" "$TMP/out.qasm" && grep -q "h q\[0\];" "$TMP/out.qasm" && grep -q "cx q\[0\], q\[1\];" "$TMP/out.qasm" && pass "target qasm OpenQASM 3.0" || { cat "$TMP/out.qasm"; fail "target qasm"; }

expect_output "native quantum Bell state (|00>=0.5, |01>=0, |10>=0, |11>=0.5)" '
allow quantum
quantum 2 qubits:
    h 0
    cnot 0, 1
say qprob of 0
say qprob of 1
say qprob of 2
say qprob of 3
say qprob1 of 0
' $'0.5\n0\n0\n0.5\n0.5'

expect_output "native quantum phase interference (H-Z-H = X -> |1>=1)" '
allow quantum
quantum 1 qubits:
    h 0
    z 0
    h 0
say qprob of 0
say qprob of 1
' $'0\n1'

echo "=== 15. Karaka-IR Dump (target ir) ==="
cat > "$TMP/ir_prog.sutra" << 'EOF'
target ir
allow quantum
quantum 2 qubits:
    h 0
    cnot 0, 1
EOF
"$SUTRA" < "$TMP/ir_prog.sutra" > "$TMP/out.kir"
grep -q "DHATU=CAP_ALLOW" "$TMP/out.kir" && grep -q "DHATU=Q_BLOCK" "$TMP/out.kir" && grep -q "DHATU=Q_GATE" "$TMP/out.kir" && pass "target ir Karaka-IR dump" || { cat "$TMP/out.kir"; fail "target ir"; }

echo "=== 16. Cybersecurity Capability Sandboxing & Utsarga-Apavada Deny ==="
expect_compile_fail "file blocked without allow" 'write "x" to file "secret.txt"' "BLOCKED:"
expect_compile_fail "deny overrides allow (Utsarga-Apavada)" $'allow file "secret.txt"\ndeny file "secret.txt"\nwrite "x" to file "secret.txt"' "BLOCKED:"
expect_compile_fail "program blocked without allow" $'shared text o size 50\nrun "date" into o' "BLOCKED:"
expect_compile_fail "port blocked without allow" $'shared text r size 50\nserve on port 9090 into r:\n    reply "hi"' "BLOCKED:"
expect_compile_fail "ai blocked without allow" $'shared decimals v size 2\nsay dot of v, v' "BLOCKED:"
expect_compile_fail "hw chip blocked without allow" $'chip c:\n    input a' "BLOCKED:"
expect_compile_fail "quantum blocked without allow" $'quantum 2 qubits:\n    h 0' "BLOCKED:"
expect_compile_fail "ffi blocked without allow" $'say ffi "x.bin"' "BLOCKED:"

echo "=== 17. Extra Stress, Timing, GHZ, HTTP JSON & Example Checks ==="
expect_output "shared map stress 10000 dynamic inserts" '
shared map huge
shared text key size 32
set i to 0
while i is less than 10000:
    clear key
    add "e" to key
    add i to key
    set entry key of huge to (i times 7)
    increase i by 1
say size of huge
clear key
add "e" to key
add 9999 to key
say entry key of huge
' $'10000\n69993'

expect_output "quantum 3-qubit GHZ state" '
allow quantum
quantum 3 qubits:
    h 0
    cnot 0, 1
    cnot 1, 2
say qprob of 0
say qprob of 1
say qprob of 7
say qprob1 of 2
' $'0.5\n0\n0.5\n0.5'

cat > "$TMP/json_web.sutra" << 'EOF'
allow port 8081
shared text req size 2000
serve on port 8081 into req:
    reply json "{\"ok\":true}"
EOF
"$SUTRA" < "$TMP/json_web.sutra" > "$TMP/jweb" && chmod +x "$TMP/jweb"
"$TMP/jweb" &
JPID=$!
sleep 0.3
JRES="$(python3 -c 'import urllib.request; r=urllib.request.urlopen("http://127.0.0.1:8081/", timeout=2); print(r.headers.get("Content-Type",""), r.read().decode())' 2>&1 || true)"
kill "$JPID" 2>/dev/null || true
wait "$JPID" 2>/dev/null || true
[[ "$JRES" == *"application/json"* && "$JRES" == *'{"ok":true}'* ]] && pass "HTTP reply json Content-Type" || { echo "  got: $JRES"; fail "HTTP reply json Content-Type"; }

"$SUTRA" < "$ROOT/examples/07_realtime_loop.sutra" > "$TMP/rt_t" && chmod +x "$TMP/rt_t"
RT_MS="$(python3 -c 'import subprocess, time; t0=time.monotonic(); subprocess.check_call(["'"$TMP/rt_t"'"], stdout=subprocess.DEVNULL); print(int((time.monotonic()-t0)*1000))')"
[ "$RT_MS" -ge 35 ] && pass "realtime monotonic sleep elapsed ${RT_MS}ms >= 35ms" || fail "realtime sleep too short (${RT_MS}ms)"

(cd "$ROOT" && ./sutractl run examples/01_core_v4.sutra > "$TMP/e1.out" && [ "$(grep -c "Recovered cleanly" "$TMP/e1.out")" -ge 1 ]) && pass "example 01_core_v4.sutra" || fail "example 01_core_v4.sutra"
(cd "$ROOT" && ./sutractl run examples/02_oop_db_ai.sutra > "$TMP/e2.out" && [ "$(grep -c "Asha 95" "$TMP/e2.out")" -ge 1 ]) && pass "example 02_oop_db_ai.sutra" || fail "example 02_oop_db_ai.sutra"
(cd "$ROOT" && ./sutractl emit examples/03_web_ui.sutra "$TMP/e3.html" >/dev/null && grep -q "<h1>Sutra Counter</h1>" "$TMP/e3.html") && pass "example 03_web_ui.sutra" || fail "example 03_web_ui.sutra"
(cd "$ROOT" && ./sutractl emit examples/04_wasm_math.sutra "$TMP/e4.wasm" >/dev/null && check_wasm_module "$TMP/e4.wasm" >/dev/null) && pass "example 04_wasm_math.sutra" || fail "example 04_wasm_math.sutra"
(cd "$ROOT" && ./sutractl emit examples/05_chip_counter.sutra "$TMP/e5.v" >/dev/null && grep -q "module counter" "$TMP/e5.v") && pass "example 05_chip_counter.sutra" || fail "example 05_chip_counter.sutra"
(cd "$ROOT" && ./sutractl run examples/06_quantum_bell.sutra > "$TMP/e6.out" && [ "$(grep -c "0.5" "$TMP/e6.out")" -ge 1 ]) && pass "example 06_quantum_bell.sutra" || fail "example 06_quantum_bell.sutra"
(cd "$ROOT" && ./sutractl emit examples/08_karaka_ir.sutra "$TMP/e8.kir" >/dev/null && grep -q "DHATU=Q_GATE" "$TMP/e8.kir") && pass "example 08_karaka_ir.sutra" || fail "example 08_karaka_ir.sutra"

echo ""
echo "=== 18. Sutra v5 Features (Interpolation, Persistent .sdb, Parallel HTTP, TCP Fetch, WASM Recursion, ARM64, GPU, Quantum v5, Pure-Sutra .so Loader, Stdlib) ==="
expect_output "string interpolation {var} + untouched JSON literal" '
set who to "Raj"
set score to 95
set gpa to 9.5
show "Hello {who}, score={score}, gpa={gpa}!"
show "{\"ok\":true}"
' $'Hello Raj, score=95, gpa=9.5!\n{"ok":true}'

# Persistent .sdb across two separate OS processes + delete from
cat > "$TMP/db_write.sutra" << 'EOF'
allow db "persist.sdb"
allow file "persist.sdb"
shared table students with id, text name, score
insert into students values 1, "Asha", 92
insert into students values 2, "Ravi", 74
insert into students values 3, "Meena", 85
delete from students where id is 2
save table students to file "persist.sdb"
EOF
cat > "$TMP/db_read.sutra" << 'EOF'
allow db "persist.sdb"
allow file "persist.sdb"
shared table students with id, text name, score
load table students from file "persist.sdb"
select from students
EOF
(cd "$TMP" && "$SUTRA" < db_write.sutra > dbw && chmod +x dbw && ./dbw && "$SUTRA" < db_read.sutra > dbr && chmod +x dbr && [ "$(./dbr)" = $'1 Asha 92\n3 Meena 85' ]) && pass "v5 persistent .sdb across 2 processes + delete from" || fail "v5 persistent .sdb across 2 processes + delete from"

# Deny db blocks save/load table
expect_compile_fail "deny db blocks save table" $'allow db "p.sdb"\ndeny db "p.sdb"\nshared table t with id\nsave table t to file "p.sdb"' "BLOCKED:"

# Concurrent HTTP serve parallel (12 concurrent requests) + 404 + native TCP fetch
cat > "$TMP/par_srv.sutra" << 'EOF'
allow port 8082
shared text req size 2000
serve parallel on port 8082 into req:
    if req starts with "GET /api":
        reply json "{\"v\":5}"
    otherwise if req starts with "GET /ok":
        reply "ok-parallel"
    otherwise:
        reply missing "not found"
EOF
cat > "$TMP/tcp_cli.sutra" << 'EOF'
allow net
shared text out size 2000
fetch "127.0.0.1" port 8082 path "/api" into out
show out
EOF
"$SUTRA" < "$TMP/par_srv.sutra" > "$TMP/par_srv" && chmod +x "$TMP/par_srv"
"$SUTRA" < "$TMP/tcp_cli.sutra" > "$TMP/tcp_cli" && chmod +x "$TMP/tcp_cli"
"$TMP/par_srv" &
PPID_SRV=$!
sleep 0.3
PAR_RES="$(python3 -c '
import concurrent.futures, urllib.request, urllib.error
def hit(i):
    return urllib.request.urlopen("http://127.0.0.1:8082/api", timeout=3).read().decode()
with concurrent.futures.ThreadPoolExecutor(max_workers=12) as ex:
    vals = list(ex.map(hit, range(12)))
code404 = 0
try:
    urllib.request.urlopen("http://127.0.0.1:8082/missing", timeout=2)
except urllib.error.HTTPError as e:
    code404 = e.code
print(len([v for v in vals if "\"v\":5" in v]), code404)
' 2>&1 || true)"
FETCH_RES="$("$TMP/tcp_cli" 2>&1 || true)"
kill "$PPID_SRV" 2>/dev/null || true
wait "$PPID_SRV" 2>/dev/null || true
[ "$PAR_RES" = "12 404" ] && pass "v5 serve parallel (12 concurrent + 404)" || { echo "  got: $PAR_RES"; fail "v5 serve parallel (12 concurrent + 404)"; }
[[ "$FETCH_RES" == *"200 OK"* && "$FETCH_RES" == *'{"v":5}'* ]] && pass "v5 native TCP/HTTP fetch client" || { echo "  got: $FETCH_RES"; fail "v5 native TCP/HTTP fetch client"; }
expect_compile_fail "fetch blocked without allow net" $'shared text r size 100\nfetch "127.0.0.1" port 80 path "/" into r' "BLOCKED:"

# Quantum v5: cz, swap, s, t, Grover 2-qubit search, qmeas Bell collapse, OpenQASM v5
expect_output "v5 quantum cz/swap/s/t + Grover 2-qubit search" '
allow quantum
quantum 2 qubits:
    x 0
    swap 0, 1
say qprob of 2
quantum 1 qubits:
    h 0
    s 0
    s 0
    h 0
say qprob of 1
quantum 1 qubits:
    h 0
    t 0
    t 0
    t 0
    t 0
    h 0
say qprob of 1
quantum 2 qubits:
    h 0
    h 1
    cz 0, 1
    h 0
    h 1
    x 0
    x 1
    cz 0, 1
    x 0
    x 1
    h 0
    h 1
say qprob of 3
set gm0 to qmeas of 0
set gm1 to qmeas of 1
say gm0
say gm1
' $'1\n1\n1\n1\n1\n1'

expect_output "v5 quantum Bell collapse preserves entanglement across shots" '
allow quantum
quantum 2 qubits:
    h 0
    cnot 0, 1
set a0 to qmeas of 0
set a1 to qmeas of 1
if a0 is a1:
    say "ok1"
quantum 2 qubits:
    h 0
    cnot 0, 1
set b0 to qmeas of 0
set b1 to qmeas of 1
if b0 is b1:
    say "ok2"
quantum 2 qubits:
    h 0
    cnot 0, 1
set c0 to qmeas of 0
set c1 to qmeas of 1
if c0 is c1:
    say "ok3"
quantum 2 qubits:
    h 0
    cnot 0, 1
set d0 to qmeas of 0
set d1 to qmeas of 1
if d0 is d1:
    say "ok4"
' $'ok1\nok2\nok3\nok4'

# Pure-Sutra ELF64 .so dynamic loader (stdlib/so_loader.sutra)
cat > "$TMP/dynlib.c" << 'EOF'
static const long W[4] = {2, 3, 5, 7};
static long add2(long x, long y) { return x + y; }
long sutra_poly(long a, long b, long c) { return add2(a * W[0], b * W[1]) + c * W[2] + W[3]; }
long sutra_fact(long n) { long r = 1; for (long i = 2; i <= n; i++) r *= i; return r; }
EOF
if command -v gcc >/dev/null 2>&1; then
    gcc -O2 -shared -fPIC -nostdlib "$TMP/dynlib.c" -o "$TMP/libdyn.so"
    cat > "$TMP/so_test.sutra" << EOF
allow ffi "$TMP/libdyn.so"
use "$ROOT/stdlib/so_loader.sutra"
set base to so_load of "$TMP/libdyn.so"
set fp to so_sym of "sutra_poly"
set ff to so_sym of "sutra_fact"
say call_addr fp with 10, 20, 3
say call_addr ff with 6
EOF
    (cd "$TMP" && "$SUTRA" < so_test.sutra > so_test && chmod +x so_test && [ "$(./so_test)" = $'102\n720' ]) && pass "v5 pure-Sutra ELF64 .so loader (PT_LOAD + SHT_DYNSYM + call_addr)" || fail "v5 pure-Sutra ELF64 .so loader"
else
    echo "SKIP: gcc not installed (v5 pure-Sutra ELF64 .so loader)"
fi
expect_compile_fail "map_exec blocked without allow ffi" $'shared bytes b size 16\nsay map_exec of b' "BLOCKED:"

# Expanded stdlib tests (math, text, json)
cat > "$TMP/std_test.sutra" << EOF
use "$ROOT/stdlib/math.sutra"
use "$ROOT/stdlib/text.sutra"
use "$ROOT/stdlib/json.sutra"
say gcd_of of 48, 18
say lcm_of of 12, 18
say is_prime of 97
say is_prime of 99
say factorial_of of 6
say clamp_val of 150, 0, 100
say sign_of of -42
say fib_of of 10
say sin_of of 1.570796
say cos_of of 0.0
say contains_text of "hello sutra world", "sutra"
do uppercase_into of "Sutra v5!"
say txt_out
do lowercase_into of "SUTRA V5!"
say txt_out
do trim_into of "   namaste   "
say txt_out
say equals_ic of "Sutra", "sUtRa"
set jf to json_get of "{\"lang\":\"Sutra\",\"v\":5}", "lang"
say json_val
set jf to json_get of "{\"lang\":\"Sutra\",\"v\":5}", "v"
say json_val
EOF
(cd "$TMP" && "$SUTRA" < std_test.sutra > std_test && chmod +x std_test && [ "$(./std_test)" = $'6\n36\n1\n0\n720\n100\n-1\n55\n1\n1\n1\nSUTRA V5!\nsutra v5!\nnamaste\n1\nSutra\n5' ]) && pass "v5 stdlib math, text, and json helpers" || fail "v5 stdlib math, text, and json helpers"

# ARM64 ELF64 header + opcode verification
"$SUTRA" < "$ROOT/apps/12_arm64_hello.sutra" > "$TMP/a12.arm64"
python3 -c '
import struct
b = open("'"$TMP/a12.arm64"'", "rb").read()
assert b[:4] == b"\x7fELF" and b[4] == 2 and b[5] == 1
e_machine, = struct.unpack_from("<H", b, 18)
e_entry, = struct.unpack_from("<Q", b, 24)
assert e_machine == 183 and e_entry == 0x400078
sub_sp, mov_x28, mov_x0_1, adr_x1, mov_x2, mov_x8_64, svc0 = struct.unpack_from("<7I", b, 0x78)
assert sub_sp == 0xd11403ff and mov_x28 == 0x910003fc, (hex(sub_sp), hex(mov_x28))
assert mov_x0_1 == 0xd2800020 and mov_x8_64 == 0xd2800808 and svc0 == 0xd4000001
assert (adr_x1 & 0x9f00001f) == 0x10000001
off = (((adr_x1 >> 5) & 0x7ffff) << 2) | ((adr_x1 >> 29) & 3)
assert b[0x84 + off : 0x84 + off + 12] == b"Namaste from"
' && pass "v5 target arm64 ELF64 header & AArch64 opcodes" || fail "v5 target arm64"

echo ""
echo "=== 19. All 12 Showcase Apps Verification ==="
(cd "$TMP" && "$SUTRA" < "$ROOT/apps/01_todo_db.sutra" > a01 && chmod +x a01 && ./a01 > a01.out && [ "$(grep -c "3 Ship 12 showcase apps 0" a01.out)" -ge 1 ]) && pass "app 01_todo_db.sutra" || fail "app 01_todo_db.sutra"
("$SUTRA" < "$ROOT/apps/01_todo_sql.sutra" > "$TMP/a01.sql" && [ "$(run_sql_check "$TMP/a01.sql")" = "3|Ship 12 showcase apps|0" ]) && pass "app 01_todo_sql.sutra (sqlite3)" || fail "app 01_todo_sql.sutra"
XOR_OUT="$(cd "$TMP" && "$SUTRA" < "$ROOT/apps/02_neural_net_xor.sutra" > a02 && chmod +x a02 && ./a02)"
python3 -c '
import re, sys
txt = sys.stdin.read()
vals = [float(x) for x in re.findall(r"= ([0-9.]+)", txt)]
assert len(vals) == 4 and vals[0] < 0.1 and vals[1] > 0.9 and vals[2] > 0.9 and vals[3] < 0.1, vals
' <<< "$XOR_OUT" && pass "app 02_neural_net_xor.sutra (SSE2 MLP converges)" || { echo "$XOR_OUT"; fail "app 02_neural_net_xor.sutra"; }
(cd "$TMP" && "$SUTRA" < "$ROOT/apps/03_vector_rag.sutra" > a03 && chmod +x a03 && RAG="$(./a03)" && [[ "$RAG" == *"Doc 2"* && "$RAG" == *"Doc 3"* && "$RAG" == *"Doc 1"* ]]) && pass "app 03_vector_rag.sutra" || fail "app 03_vector_rag.sutra"
"$SUTRA" < "$ROOT/apps/04_web_dashboard.sutra" > "$TMP/a04s" && chmod +x "$TMP/a04s"
"$SUTRA" < "$ROOT/apps/04_http_client.sutra" > "$TMP/a04c" && chmod +x "$TMP/a04c"
"$TMP/a04s" & SPID=$!; sleep 0.3
C04="$("$TMP/a04c" 2>&1 || true)"
kill "$SPID" 2>/dev/null || true; wait "$SPID" 2>/dev/null || true
[[ "$C04" == *"\"engine\":\"Sutra v5\""* ]] && pass "app 04_web_dashboard + 04_http_client" || { echo "  got: $C04"; fail "app 04_web_dashboard + 04_http_client"; }
(cd "$TMP" && "$SUTRA" < "$ROOT/apps/05_quantum_lab.sutra" > a05 && chmod +x a05 && ./a05 > a05.out && [ "$(grep -c "Grover P(|11>)=1" a05.out)" -ge 1 ]) && pass "app 05_quantum_lab.sutra" || fail "app 05_quantum_lab.sutra"
("$SUTRA" < "$ROOT/apps/05_quantum_grover_qasm.sutra" > "$TMP/a05q.qasm" && [ "$(grep -c "cz q\[0\], q\[1\];" "$TMP/a05q.qasm")" -ge 1 ]) && pass "app 05_quantum_grover_qasm.sutra" || fail "app 05_quantum_grover_qasm.sutra"
("$SUTRA" < "$ROOT/apps/06_cpu_alu_chip.sutra" > "$TMP/a06.v" && [ "$(grep -c "module sutra_alu_counter" "$TMP/a06.v")" -ge 1 ]) && pass "app 06_cpu_alu_chip.sutra" || fail "app 06_cpu_alu_chip.sutra"
PID_OUT="$(cd "$TMP" && "$SUTRA" < "$ROOT/apps/07_robotics_pid.sutra" > a07 && chmod +x a07 && ./a07)"
[[ "$PID_OUT" == *"cycle=24 pos=99."* ]] && pass "app 07_robotics_pid.sutra (converges to 100)" || { echo "$PID_OUT" | tail -n 5; fail "app 07_robotics_pid.sutra"; }
"$SUTRA" < "$ROOT/apps/08_wasm_fib.sutra" > "$TMP/a08.wasm"
if command -v node >/dev/null 2>&1; then
    W08="$(check_wasm_module "$TMP/a08.wasm" 'const fs=require("fs");const b=fs.readFileSync(process.argv[1]);if(!WebAssembly.validate(b))process.exit(1);const i=new WebAssembly.Instance(new WebAssembly.Module(b));console.log(i.exports.fib(20n).toString(),i.exports.fact(10n).toString(),i.exports.quad_plus_one(10n).toString());')"
    [ "$W08" = "6765 3628800 41" ] && pass "app 08_wasm_fib.sutra (fib/fact/quad in Node.js)" || { echo "  got: $W08"; fail "app 08_wasm_fib.sutra"; }
else
    [ "$(check_wasm_module "$TMP/a08.wasm")" = "HEADER_OK" ] && pass "app 08_wasm_fib.sutra (node absent; header verified)" || fail "app 08_wasm_fib.sutra"
fi
KV_OUT="$(cd "$ROOT/apps" && "$SUTRA" < 09_json_kv_cli.sutra > "$TMP/a09" && chmod +x "$TMP/a09" && "$TMP/a09")"
[[ "$KV_OUT" == *"Entries=2 ASHA=98 RAVI=87"* && "$KV_OUT" == *"SET ASHA=98; SET RAVI=87;"* ]] && pass "app 09_json_kv_cli.sutra" || { echo "  got: $KV_OUT"; fail "app 09_json_kv_cli.sutra"; }
("$SUTRA" < "$ROOT/apps/10_habit_tracker_ui.sutra" > "$TMP/a10.html" && [ "$(grep -c "sutraAdd('focus',25)" "$TMP/a10.html")" -ge 1 ]) && pass "app 10_habit_tracker_ui.sutra" || fail "app 10_habit_tracker_ui.sutra"
("$SUTRA" < "$ROOT/apps/11_gpu_kernels_cuda.sutra" > "$TMP/a11.cu" && [ "$(grep -c "__global__ void sutra_matmul" "$TMP/a11.cu")" -ge 1 ]) && pass "app 11_gpu_kernels_cuda.sutra" || fail "app 11_gpu_kernels_cuda.sutra"
("$SUTRA" < "$ROOT/apps/11_gpu_kernels_wgsl.sutra" > "$TMP/a11.wgsl" && [ "$(grep -c "fn sutra_sigmoid" "$TMP/a11.wgsl")" -ge 1 ]) && pass "app 11_gpu_kernels_wgsl.sutra" || fail "app 11_gpu_kernels_wgsl.sutra"
check_elf_arm64 "$TMP/a12.arm64" && pass "app 12_arm64_hello.sutra (ELF64 EM_AARCH64=183)" || fail "app 12_arm64_hello.sutra"

echo ""
echo "=== 20. Sutra v6 Core, Diagnostics, Defs, Aliases, OS Syscalls & CLI ==="
VER_OUT="$("$SUTRA" --version 2>&1 || true)"
[ "$VER_OUT" = "Sutra v10.0.0" ] && pass "v10.0 --version prints Sutra v10.0.0" || { echo "  got: [$VER_OUT]"; fail "v10.0 --version prints Sutra v10.0.0"; }
HELP_RC=0
HELP_OUT="$("$SUTRA" --help 2>&1)" || HELP_RC=$?
[ "$HELP_RC" -eq 0 ] && [[ "$HELP_OUT" == *"Usage:"* && "$HELP_OUT" == *"--check-json"* ]] && pass "v6 --help prints usage and flags" || { echo "  rc=$HELP_RC out=$HELP_OUT"; fail "v6 --help prints usage and flags"; }

# Multi-error diagnostics (--check-json + --check human mode)
cat > "$TMP/v6_multi_err.sutra" << 'EOF'
set counter to 1
keep MAX_TRIES as 5
show countr
set MAX_TRIES to 6
set bad_expr to 1 plus 2 times 3
EOF
MULTI_JSON="$("$SUTRA" --check-json "$TMP/v6_multi_err.sutra" 2>/dev/null || true)"
python3 - "$MULTI_JSON" << 'PY' && pass "v6 --check-json reports E004+hint, E005, E006 simultaneously" || { echo "  json: $MULTI_JSON"; fail "v6 --check-json reports E004+hint, E005, E006 simultaneously"; }
import json, sys
obj = json.loads(sys.argv[1])
assert obj.get("ok") is False, obj
errs = obj.get("errors", [])
assert len(errs) >= 3, errs
for e in errs:
    for k in ("line", "col", "severity", "code", "message", "hint"):
        assert k in e, f"missing {k} in {e}"
codes = {e["code"] for e in errs}
assert {"E004", "E005", "E006"}.issubset(codes), codes
e004 = [e for e in errs if e["code"] == "E004"]
assert any("counter" in e["hint"] for e in e004), e004
PY

HUMAN_RC=0
HUMAN_OUT="$("$SUTRA" --check "$TMP/v6_multi_err.sutra" 2>&1)" || HUMAN_RC=$?
[ "$HUMAN_RC" -eq 1 ] && [[ "$HUMAN_OUT" == *"E004"* && "$HUMAN_OUT" == *"E005"* && "$HUMAN_OUT" == *"E006"* ]] && pass "v6 --check human mode exits 1 with E004/E005/E006" || { echo "  rc=$HUMAN_RC out=$HUMAN_OUT"; fail "v6 --check human mode exits 1 with E004/E005/E006"; }

cat > "$TMP/v6_clean.sutra" << 'EOF'
define CLEAN_VAL as 42
show CLEAN_VAL
EOF
CLEAN_JSON="$("$SUTRA" --check-json "$TMP/v6_clean.sutra" 2>/dev/null || true)"
python3 - "$CLEAN_JSON" << 'PY' && pass "v6 --check-json clean file returns ok:true" || { echo "  json: $CLEAN_JSON"; fail "v6 --check-json clean file returns ok:true"; }
import json, sys
obj = json.loads(sys.argv[1])
assert obj == {"ok": True, "errors": []}, obj
PY

# use defs + define + keep (literal & dynamic) + conversational aliases + ask user
cat > "$TMP/v6_demo.defs.sutra" << 'EOF'
define GREET_WORD as "Namaste"
define LIMIT_N as 5
keep BASE_VAL as 10
to double_it with n:
    give back n times 2
EOF
cat > "$TMP/v6_demo.sutra" << 'EOF'
allow screen
allow input
use defs "v6_demo.defs.sutra"
shared text uname size 64
ask user "Name:" into uname
make score be double_it of LIMIT_N
keep dyn_total as score plus BASE_VAL
when score is less than 5:
    show "low"
otherwise when score is 10:
    show GREET_WORD
    show "user={uname} dyn={dyn_total}"
otherwise:
    show "high"
make ticks be 0
repeat 3 times:
    increase ticks by 1
show "ticks={ticks}"
EOF
(cd "$TMP" && "$SUTRA" < v6_demo.sutra > v6_demo && chmod +x v6_demo && V6_OUT="$(printf 'Asha\n' | ./v6_demo)" && [ "$V6_OUT" = $'Name: Namaste\nuser=Asha dyn=20\nticks=3' ]) && pass "v6 use defs, define, literal/dynamic keep, aliases, ask user" || { echo "  got: [${V6_OUT:-<error>}]"; fail "v6 use defs, define, literal/dynamic keep, aliases, ask user"; }

expect_compile_fail "v6 read-only literal keep reassignment blocked (E005)" $'keep K_LIT as 5\nset K_LIT to 6' "read-only"
expect_compile_fail "v6 read-only dynamic keep reassignment blocked (E005)" $'make x be 3\nkeep k_dyn as x times 2\nset k_dyn to 9' "read-only"

# Real OS syscalls (args, env, cwd, chdir, mkdir, dynamic write, getdents64, faccessat, rename, unlink/rmdir)
cat > "$TMP/v6_os_syscalls.sutra" << EOF
allow screen
allow os
allow env
keep base_dir as "$TMP/v6_os_dir"
keep alt_dir as "$TMP/v6_os_dir_sub"
keep file_a as "$TMP/v6_os_dir/a.txt"
keep file_b as "$TMP/v6_os_dir/b.txt"
shared text b_arg size 128
shared text b_env size 512
shared text b_cwd1 size 512
shared text b_cwd2 size 512
shared text b_list size 1024
shared text b_dyn size 256
make ac be args count
arg 1 into b_arg
env "HOME" into b_env
current folder into b_cwd1
make folder base_dir
make mk1 be status
make folder alt_dir
make mk2 be status
clear b_dyn
add file_a to b_dyn
write "hello-v6-os" to file b_dyn
make ex_a0 be file exists b_dyn
list files in base_dir into b_list
make lcnt be status
rename file b_dyn to file_b
make mv_rc be status
make ex_a1 be file exists b_dyn
make ex_b1 be file exists file_b
change folder alt_dir
make cd_rc be status
current folder into b_cwd2
change folder b_cwd1
delete file file_b
make rm_f be status
delete file base_dir
make rm_d1 be status
delete file alt_dir
make rm_d2 be status
make ex_dir_end be file exists base_dir
show "ac={ac}|arg1={b_arg}|home={b_env}|mk={mk1},{mk2}|ex={ex_a0},{ex_a1},{ex_b1},{ex_dir_end}|list={lcnt}:{b_list}|mv={mv_rc}|cd={cd_rc}|cwd2={b_cwd2}|rm={rm_f},{rm_d1},{rm_d2}"
EOF
(cd "$TMP" && "$SUTRA" < v6_os_syscalls.sutra > v6_os_bin && chmod +x v6_os_bin && OS_OUT="$(./v6_os_bin arg_one)" && [[ "$OS_OUT" == *"ac=2|arg1=arg_one|home=$HOME|mk=0,0|ex=1,0,1,0|list=1:a.txt"* && "$OS_OUT" == *"|mv=0|cd=0|cwd2=$TMP/v6_os_dir_sub|rm=0,0,0"* ]]) && pass "v6 real OS syscalls (args/env/cwd/chdir/mkdir/write/list/exists/rename/delete)" || { echo "  got: ${OS_OUT:-<compile error>}"; fail "v6 real OS syscalls"; }

# Utsarga-Apavada capability denials for v6 OS/env/folder & '..' path escape
expect_compile_fail "v6 deny env overrides allow os and allow env" $'allow os\nallow env\ndeny env\nshared text e size 64\nenv "HOME" into e' "BLOCKED:"
expect_compile_fail "v6 deny folder overrides allow folder" $'allow folder "${TMPDIR:-/tmp}/sutra_deny_d"\ndeny folder "${TMPDIR:-/tmp}/sutra_deny_d"\nmake folder "${TMPDIR:-/tmp}/sutra_deny_d"' "BLOCKED:"
expect_compile_fail "v6 deny os overrides allow os" $'allow os\ndeny os\nshared text d size 64\nadd "${TMPDIR:-/tmp}/x" to d\nmake folder d' "BLOCKED:"
expect_compile_fail "v6 .. path escape blocked under allow folder" $'allow folder "${TMPDIR:-/tmp}/sutra_safe_d"\nwrite "x" to file "${TMPDIR:-/tmp}/sutra_safe_d/../evil.txt"' "BLOCKED:"

# stdlib/os.sutra harness
cat > "$TMP/v6_stdlib_os.sutra" << EOF
allow screen
allow os
allow env
use "$ROOT/stdlib/os.sutra"
keep dpath as "$TMP/v6_std_os_dir"
make ac be os_arg_count
make alen be os_get_arg of 1
show "ac={ac} a1={os_out}"
make hlen be os_get_env of "HOME"
show "home={os_out}"
make clen be os_cwd
shared text saved_cwd size 512
add os_out to saved_cwd
make jlen be os_join_path of dpath, "alpha.txt"
show "join={os_path_buf}"
shared text pa size 256
shared text pb size 256
add os_path_buf to pa
make j2 be os_join_path of dpath, "beta.txt"
add os_path_buf to pb
make mk_rc be os_ensure_folder of dpath
make wr_rc be os_write_file of pa, "os-lib-ok"
make ha be os_has_file of pa
make ls_rc be os_list_dir of dpath
make ec be os_entry_count of os_out
make rn_rc be os_rename of pa, pb
make hb be os_has_file of pb
make cd_rc be os_chdir of dpath
make cl2 be os_cwd
show "cwd2={os_out}"
make cd_back be os_chdir of saved_cwd
make df_rc be os_delete of pb
make dd_rc be os_delete of dpath
make hd be os_has_file of dpath
show "rc={mk_rc},{wr_rc},{ha},{ls_rc},{ec},{rn_rc},{hb},{cd_rc},{cd_back},{df_rc},{dd_rc},{hd}"
EOF
(cd "$TMP" && "$SUTRA" < v6_stdlib_os.sutra > v6_stdlib_os && chmod +x v6_stdlib_os && STDOS_OUT="$(./v6_stdlib_os extra_arg)" && [[ "$STDOS_OUT" == *"ac=2 a1=extra_arg"* && "$STDOS_OUT" == *"home=$HOME"* && "$STDOS_OUT" == *"join=$TMP/v6_std_os_dir/alpha.txt"* && "$STDOS_OUT" == *"cwd2=$TMP/v6_std_os_dir"* && "$STDOS_OUT" == *"rc=0,0,1,1,1,0,1,0,0,0,0,0"* ]]) && pass "v6 stdlib/os.sutra helpers" || { echo "  got: ${STDOS_OUT:-<error>}"; fail "v6 stdlib/os.sutra helpers"; }

# stdlib/defs_starter.defs.sutra via companion auto-load
mkdir -p "$TMP/starter_pair"
cp "$ROOT/stdlib/defs_starter.defs.sutra" "$TMP/starter_pair/app.defs.sutra"
cat > "$TMP/starter_pair/app.sutra" << 'EOF'
show APP_LABEL
show TAX_RATE_PCT
show BUILD_MODE
show abs_val of -7
show clamp_int of 150, 0, DEFAULT_LIMIT
show pct_of of 200, TAX_RATE_PCT
show is_even of 42
do tag_label of "OK", "Starter"
show starter_buf
EOF
STARTER_OUT="$("$ROOT/sutractl" run "$TMP/starter_pair/app.sutra" 2>&1 || true)"
[ "$STARTER_OUT" = $'Sutra Starter App\n18\nlocal\n7\n100\n36\n1\n[OK] Starter' ] && pass "v6 stdlib/defs_starter.defs.sutra companion auto-load" || { echo "  got: [$STARTER_OUT]"; fail "v6 stdlib/defs_starter.defs.sutra companion auto-load"; }

# apps/13_os_file_manager.sutra
(cd "$TMP" && "$SUTRA" < "$ROOT/apps/13_os_file_manager.sutra" > a13 && chmod +x a13 && A13_OUT="$(./a13)" && [[ "$A13_OUT" == *"argc=1"* && "$A13_OUT" == *"HOME=$HOME"* && "$A13_OUT" == *"mkdir status=0"* && "$A13_OUT" == *"entries count=2"* && "$A13_OUT" == *"rename status=0"* && "$A13_OUT" == *"rmdir status=0"* && "$A13_OUT" == *"demo_dir exists (after cleanup)=0"* && "$A13_OUT" == *"=== Done (3 ticks logged) ==="* ]]) && pass "app 13_os_file_manager.sutra" || { echo "  got: ${A13_OUT:-<error>}"; fail "app 13_os_file_manager.sutra"; }

# sutractl check & check --json with companion .defs.sutra line remapping
mkdir -p "$TMP/remap"
cat > "$TMP/remap/unit.defs.sutra" << 'EOF'
define GOOD_LIMIT as 10
keep READ_ONLY_N as 7
# comment line
show ghost_def_var
EOF
cat > "$TMP/remap/unit.sutra" << 'EOF'
set READ_ONLY_N to 8
show GOOD_LIMI
set mix to 1 plus 2 times 3
EOF
RM_JSON="$("$ROOT/sutractl" check --json "$TMP/remap/unit.sutra" 2>&1 || true)"
python3 - "$RM_JSON" << 'PY' && pass "sutractl check --json companion .defs.sutra line remapping" || { echo "  json: $RM_JSON"; fail "sutractl check --json companion .defs.sutra line remapping"; }
import json, sys
obj = json.loads(sys.argv[1])
assert obj.get("ok") is False, obj
errs = obj.get("errors", [])
defs_errs = [e for e in errs if e["file"].endswith("unit.defs.sutra")]
main_errs = [e for e in errs if e["file"].endswith("unit.sutra")]
assert any(e["line"] == 4 and e["code"] == "E004" for e in defs_errs), errs
assert any(e["line"] == 1 and e["code"] == "E005" for e in main_errs), errs
assert any(e["line"] == 2 and e["code"] == "E004" and "GOOD_LIMIT" in e.get("hint", "") for e in main_errs), errs
assert any(e["line"] == 3 and e["code"] == "E006" for e in main_errs), errs
PY
RM_HRC=0
RM_HOUT="$("$ROOT/sutractl" check "$TMP/remap/unit.sutra" 2>&1)" || RM_HRC=$?
[ "$RM_HRC" -eq 1 ] && [[ "$RM_HOUT" == *"unit.defs.sutra:4:"* && "$RM_HOUT" == *"unit.sutra:1:"* && "$RM_HOUT" == *"unit.sutra:2:"* && "$RM_HOUT" == *"unit.sutra:3:"* ]] && pass "sutractl check human mode exits 1 with remapped file:line" || { echo "  rc=$RM_HRC out=$RM_HOUT"; fail "sutractl check human mode exits 1 with remapped file:line"; }

# Scripted sutractl repl (:defs, multi-line block, bad-line rejection, :check, :quit)
REPL_RC=0
REPL_OUT="$(printf '%s\n' \
    ':defs define BASE_X as 10' \
    ':defs to triple_x with n:' \
    '    give back n times 3' \
    '' \
    'repeat 2 times:' \
    '    show triple_x of BASE_X' \
    '' \
    'set BASE_X to 99' \
    ':check' \
    ':quit' \
    | "$ROOT/sutractl" repl 2>&1)" || REPL_RC=$?
[ "$REPL_RC" -eq 0 ] && [[ "$REPL_OUT" == *"(added to session defs)"* && "$REPL_OUT" == *"30"* && "$REPL_OUT" == *"E005"* && "$REPL_OUT" == *"(rejected"* && "$REPL_OUT" == *"[OK] session.sutra"* ]] && pass "sutractl repl (:defs, multi-line block, bad-line rejection, :quit)" || { echo "  rc=$REPL_RC out=$REPL_OUT"; fail "sutractl repl (:defs, multi-line block, bad-line rejection, :quit)"; }

echo ""
echo "=== 21. Sutra Studio Backend & UI Integration ==="
# Static UI & launcher checks first (no server required)
check_js_syntax "$ROOT/studio/ui/index.html" "$TMP/studio_ui.js" "studio/ui/index.html JS syntax validated via Node.js"
python3 -c 'import py_compile, sys; py_compile.compile(sys.argv[1], cfile=sys.argv[2], doraise=True)' "$ROOT/studio/desktop_launcher.py" "$TMP/desktop_launcher.pyc" && pass "studio/desktop_launcher.py compiles cleanly (py_compile)" || fail "studio/desktop_launcher.py compiles cleanly (py_compile)"

# Ensure port 7420 is free before launching Studio (ignore TIME_WAIT sockets)
PORT_BUSY="$(python3 -c '
import socket
s = socket.socket()
s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
try:
    s.bind(("127.0.0.1", 7420))
    print("0")
except OSError:
    print("1")
finally:
    s.close()
')"
if [ "$PORT_BUSY" = "1" ]; then
    fail "studio port 7420 initially free"
else
    (cd "$ROOT" && exec "$ROOT/studio/sutra-studio") > "$TMP/studio.log" 2>&1 &
    STUDIO_PID=$!
    STUDIO_READY="$(python3 -c '
import time, urllib.request
for _ in range(40):
    try:
        with urllib.request.urlopen("http://127.0.0.1:7420/", timeout=1) as r:
            if r.status == 200:
                print("1")
                raise SystemExit(0)
    except Exception:
        time.sleep(0.1)
print("0")
')"
    if [ "$STUDIO_READY" != "1" ]; then
        echo "  studio log: $(cat "$TMP/studio.log")"
        fail "studio/sutra-studio startup on 127.0.0.1:7420"
    else
        # Spawn mock local Ollama HTTP server on ephemeral localhost port
        python3 - "$TMP/ollama_port" "$TMP/ollama_reqs.jsonl" << 'PY' &
import json, sys
from http.server import BaseHTTPRequestHandler, HTTPServer

port_file, req_file = sys.argv[1], sys.argv[2]

class H(BaseHTTPRequestHandler):
    def do_POST(self):
        n = int(self.headers.get("Content-Length", "0"))
        raw = self.rfile.read(n).decode("utf-8", errors="replace")
        with open(req_file, "a", encoding="utf-8") as f:
            f.write(json.dumps({"path": self.path, "body": raw}) + "\n")
        resp = json.dumps({"response": "mock-ollama-ok"}).encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(resp)))
        self.end_headers()
        self.wfile.write(resp)
    def log_message(self, *args):
        pass

srv = HTTPServer(("127.0.0.1", 0), H)
with open(port_file, "w", encoding="utf-8") as f:
    f.write(str(srv.server_address[1]))
srv.serve_forever()
PY
        MOCK_OLLAMA_PID=$!
        for _ in $(seq 1 30); do
            [ -s "$TMP/ollama_port" ] && break
            sleep 0.05
        done
        MOCK_PORT="$(cat "$TMP/ollama_port")"
        printf 'CANARY_NO_DISK_READ_77123\n' > "$TMP/ai_canary.txt"

        STUDIO_RES="$(python3 - "$TMP" "$ROOT" "$MOCK_PORT" << 'PY'
import base64, json, os, socket, subprocess, sys, urllib.error, urllib.request

tmp, root, mock_port = sys.argv[1], sys.argv[2], int(sys.argv[3])
base = "http://127.0.0.1:7420"
results = []

def record(name, ok, detail=""):
    results.append((name, bool(ok), detail))

def req(method, path, payload=None, timeout=10):
    data = None
    headers = {}
    if payload is not None:
        data = json.dumps(payload).encode("utf-8")
        headers["Content-Type"] = "application/json"
    r = urllib.request.Request(base + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(r, timeout=timeout) as resp:
            return resp.status, dict(resp.headers), resp.read().decode("utf-8", errors="replace")
    except urllib.error.HTTPError as e:
        return e.code, dict(e.headers), e.read().decode("utf-8", errors="replace")

# 1. GET /
st, hdrs, body = req("GET", "/")
ct = hdrs.get("Content-Type", hdrs.get("content-type", ""))
record("studio GET / serves 200 HTML", st == 200 and "text/html" in ct and "Sutra Studio" in body, f"st={st} ct={ct}")

# 2. GET /api/files (+ 403 traversal checks)
st, _, body = req("GET", "/api/files?dir=.")
j = json.loads(body) if body.startswith("{") else {}
names = {e["name"]: e["type"] for e in j.get("entries", [])}
record("studio GET /api/files lists workspace", st == 200 and j.get("ok") is True and names.get("sutra") == "file" and names.get("src") == "dir", f"st={st}")

st_trav, _, _ = req("GET", "/api/files?dir=../../etc")
st_etc, _, _ = req("GET", "/api/files?dir=/etc")
record("studio GET /api/files blocks traversal and outside-workspace (403)", st_trav == 403 and st_etc == 403, f"trav={st_trav} etc={st_etc}")

# 3. POST /api/file/new | save | read | delete (strictly under $TMP)
crud_dir = os.path.join(tmp, "studio_crud")
crud_file = os.path.join(crud_dir, "demo.sutra")
crud_defs = os.path.join(crud_dir, "demo.defs.sutra")
st_nd, _, _ = req("POST", "/api/file/new", {"path": crud_dir, "kind": "dir"})
st_nf, _, _ = req("POST", "/api/file/new", {"path": crud_file, "kind": "file"})
st_sv, _, _ = req("POST", "/api/file/save", {
    "path": crud_file,
    "content": "show GREET_S\n",
    "defs_content": "define GREET_S as \"hi-studio\"\n",
})
st_rd, _, rd_body = req("POST", "/api/file/read", {"path": crud_file})
rd_j = json.loads(rd_body) if rd_body.startswith("{") else {}
st_dd, _, _ = req("POST", "/api/file/delete", {"path": crud_defs})
st_df, _, _ = req("POST", "/api/file/delete", {"path": crud_file})
st_dr, _, _ = req("POST", "/api/file/delete", {"path": crud_dir})
st_bad_del, _, _ = req("POST", "/api/file/delete", {"path": root})
crud_ok = (
    st_nd == 200 and st_nf == 200 and st_sv == 200 and st_rd == 200
    and rd_j.get("content") == "show GREET_S\n"
    and rd_j.get("defs_content") == "define GREET_S as \"hi-studio\"\n"
    and st_dd == 200 and st_df == 200 and st_dr == 200
    and not os.path.exists(crud_dir)
    and st_bad_del == 403
)
record("studio POST /api/file/new|save|read|delete round-trip + guard", crud_ok, f"statuses={st_nd},{st_nf},{st_sv},{st_rd},{st_dd},{st_df},{st_dr},{st_bad_del}")

# 4. POST /api/check (clean + multi-error with .defs.sutra)
st_c1, _, c1_body = req("POST", "/api/check", {
    "path": "demo.sutra",
    "content": "show APP_NAME\n",
    "defs_content": "define APP_NAME as \"StudioOK\"\n",
})
c1 = json.loads(c1_body) if c1_body.startswith("{") else {}
st_c2, _, c2_body = req("POST", "/api/check", {
    "path": "demo.sutra",
    "content": "show APP_NAM\nset LOCK_V to 2\nset z to 1 plus 2 times 3\n",
    "defs_content": "define APP_NAME as \"StudioOK\"\nkeep LOCK_V as 1\n",
})
c2 = json.loads(c2_body) if c2_body.startswith("{") else {}
c2_codes = {e.get("code") for e in c2.get("errors", [])}
record("studio POST /api/check clean + multi-error with defs", st_c1 == 200 and c1.get("ok") is True and st_c2 == 200 and c2.get("ok") is False and {"E004", "E005", "E006"}.issubset(c2_codes), f"c1={c1} codes={c2_codes}")

# 5. POST /api/run (native + target html preview_html + timeout guard)
st_rn, _, rn_body = req("POST", "/api/run", {
    "path": "run.sutra",
    "content": "show GREET_V\n",
    "defs_content": "define GREET_V as \"studio-ran\"\n",
})
rn = json.loads(rn_body) if rn_body.startswith("{") else {}
record("studio POST /api/run native execution with defs", st_rn == 200 and rn.get("ok") is True and rn.get("exit_code") == 0 and rn.get("stdout", "").strip() == "studio-ran", f"rn={rn}")

st_rh, _, rh_body = req("POST", "/api/run", {
    "path": "ui.sutra",
    "content": "target html\nui page \"Demo\":\n    ui heading \"Studio Preview\"\n",
    "defs_content": "",
})
rh = json.loads(rh_body) if rh_body.startswith("{") else {}
record("studio POST /api/run target html returns preview_html", st_rh == 200 and rh.get("ok") is True and "<h1>Studio Preview</h1>" in rh.get("preview_html", ""), f"rh_ok={rh.get('ok')}")

st_rt, _, rt_body = req("POST", "/api/run", {
    "path": "loop.sutra",
    "content": "set x to 0\nwhile 1 is 1:\n    increase x by 1\n",
    "defs_content": "",
}, timeout=12)
rt = json.loads(rt_body) if rt_body.startswith("{") else {}
record("studio POST /api/run timeout guard (exit_code 124)", st_rt == 200 and rt.get("ok") is False and rt.get("exit_code") == 124, f"rt={rt}")

# 6. POST /api/emit (wasm base64 validated via Node.js WebAssembly.validate)
st_ew, _, ew_body = req("POST", "/api/emit", {
    "path": "math.sutra",
    "content": "to add_pair with a, b:\n    give back a plus b\n",
    "defs_content": "",
    "target": "wasm",
})
ew = json.loads(ew_body) if ew_body.startswith("{") else {}
wasm_ok = False
if st_ew == 200 and ew.get("ok") is True and ew.get("b64"):
    wasm_path = os.path.join(tmp, "studio_emit.wasm")
    with open(wasm_path, "wb") as wf:
        wf.write(base64.b64decode(ew["b64"]))
    import shutil, struct
    if shutil.which("node"):
        proc = subprocess.run(
            ["node", "-e", 'const fs=require("fs");const b=fs.readFileSync(process.argv[1]);if(!WebAssembly.validate(b))process.exit(1);const i=new WebAssembly.Instance(new WebAssembly.Module(b));console.log(i.exports.add_pair(17n,25n).toString());', wasm_path],
            capture_output=True, text=True,
        )
        wasm_ok = (proc.returncode == 0 and proc.stdout.strip() == "42")
        wasm_detail = f"st={st_ew} ok={ew.get('ok')} nw={proc.stdout.strip()}/{proc.stderr.strip()}"
    else:
        wb = open(wasm_path, "rb").read()
        wasm_ok = (len(wb) >= 8 and wb[:4] == b"\x00asm" and struct.unpack_from("<I", wb, 4)[0] == 1)
record("studio POST /api/emit wasm base64 valid in Node.js", wasm_ok, f"st={st_ew} ok={ew.get('ok')}")

# 7. POST /api/exec (403 disabled, 200 enabled)
st_ex0, _, _ = req("POST", "/api/exec", {"command": "echo nope", "enabled": False})
st_ex1, _, ex1_body = req("POST", "/api/exec", {"command": "echo studio_exec_ok", "enabled": True})
ex1 = json.loads(ex1_body) if ex1_body.startswith("{") else {}
record("studio POST /api/exec gated by enabled flag (403/200)", st_ex0 == 403 and st_ex1 == 200 and ex1.get("ok") is True and "studio_exec_ok" in ex1.get("stdout", ""), f"ex0={st_ex0} ex1={st_ex1}")

# 8. POST /api/ai/ask (non-localhost 403, offline builtin_hints, mock Ollama direct_access:false)
st_ai_ext, _, _ = req("POST", "/api/ai/ask", {"url": "http://example.com:11434", "prompt": "hi"})
st_ai_evil, _, _ = req("POST", "/api/ai/ask", {"url": "http://localhost.evil.com:11434", "prompt": "hi"})
record("studio POST /api/ai/ask rejects non-localhost URLs (403)", st_ai_ext == 403 and st_ai_evil == 403, f"ext={st_ai_ext} evil={st_ai_evil}")

sock = socket.socket()
sock.bind(("127.0.0.1", 0))
dead_port = sock.getsockname()[1]
sock.close()
st_ai_off, _, ai_off_body = req("POST", "/api/ai/ask", {
    "url": f"http://127.0.0.1:{dead_port}",
    "prompt": "fix error",
    "mirror_code": "set x to 1 plus 2 times 3",
    "diagnostics": [{"line": 1, "col": 10, "code": "E006", "message": "mixed precedence", "hint": "add parens"}],
    "direct_access": False,
})
ai_off = json.loads(ai_off_body) if ai_off_body.startswith("{") else {}
record("studio POST /api/ai/ask offline builtin_hints fallback", st_ai_off == 200 and ai_off.get("ok") is True and ai_off.get("source") == "builtin_hints" and "E006" in ai_off.get("reply", ""), f"ai_off={ai_off}")

canary_path = os.path.join(tmp, "ai_canary.txt")
st_ai_mk, _, ai_mk_body = req("POST", "/api/ai/ask", {
    "url": f"http://127.0.0.1:{mock_port}",
    "model": "mock-model:1b",
    "prompt": "explain code",
    "mirror_code": "show 1",
    "diagnostics": [],
    "direct_access": False,
    "file_path": canary_path,
})
ai_mk = json.loads(ai_mk_body) if ai_mk_body.startswith("{") else {}
req_log = os.path.join(tmp, "ollama_reqs.jsonl")
logged = open(req_log, "r", encoding="utf-8").read() if os.path.exists(req_log) else ""
record(
    "studio POST /api/ai/ask mock Ollama honors direct_access:false",
    st_ai_mk == 200 and ai_mk.get("ok") is True and ai_mk.get("source") == "mock-model:1b" and ai_mk.get("reply") == "mock-ollama-ok" and "CANARY_NO_DISK_READ_77123" not in logged and "/api/generate" in logged,
    f"ai_mk={ai_mk} logged_len={len(logged)}",
)

# 9. Unknown route -> 404
st_404, _, _ = req("GET", "/api/does-not-exist")
record("studio unknown route returns 404", st_404 == 404, f"st={st_404}")

# Section 22 live Studio v7 checks (written to file to report under Section 22)
s22 = []
st_libs, libs_hdrs, libs_body = req("GET", "/api/libraries")
libs_j = json.loads(libs_body) if libs_body.startswith("{") else {}
lib_names = {x.get("name") for x in libs_j.get("libraries", []) if isinstance(x, dict)}
s22.append((
    "v9 studio GET /api/libraries returns ok:true with 20 libs",
    st_libs == 200 and libs_j.get("ok") is True and len(libs_j.get("libraries", [])) == 21 and {"stats", "web", "ai", "quantum", "llm", "media", "crypto", "cyber", "crypto_tls"}.issubset(lib_names),
    f"st={st_libs} ok={libs_j.get('ok')} count={len(libs_j.get('libraries', []))}",
))
st_rd_lib, _, rd_lib_body = req("POST", "/api/file/read", {"path": "stdlib/stats.sutra"})
rd_lib_j = json.loads(rd_lib_body) if rd_lib_body.startswith("{") else {}
s22.append((
    "v7 studio POST /api/file/read opens stdlib/stats.sutra",
    st_rd_lib == 200 and rd_lib_j.get("ok") is True and "to decimal arr_mean" in rd_lib_j.get("content", ""),
    f"st={st_rd_lib} ok={rd_lib_j.get('ok')}",
))
st_fav, fav_hdrs, fav_body = req("GET", "/favicon.ico")
fav_ct = fav_hdrs.get("Content-Type", fav_hdrs.get("content-type", ""))
s22.append((
    "v7 studio GET /favicon.ico returns 200 image/svg+xml",
    st_fav == 200 and "image/svg+xml" in fav_ct and "<svg" in fav_body,
    f"st={st_fav} ct={fav_ct}",
))
with open(os.path.join(tmp, "s22_studio.txt"), "w", encoding="utf-8") as sf:
    for name, ok, detail in s22:
        if ok:
            sf.write(f"PASS: {name}\n")
        else:
            sf.write(f"  detail: {detail}\nFAIL: {name}\n")

for name, ok, detail in results:
    if ok:
        print(f"PASS: {name}")
    else:
        print(f"  detail: {detail}")
        print(f"FAIL: {name}")
PY
)"
        while IFS= read -r line; do
            echo "$line"
            case "$line" in
                "PASS: "*) PASS=$((PASS + 1)) ;;
                "FAIL: "*) FAIL=$((FAIL + 1)) ;;
            esac
        done <<< "$STUDIO_RES"

        kill "$MOCK_OLLAMA_PID" 2>/dev/null || true
        wait "$MOCK_OLLAMA_PID" 2>/dev/null || true
        MOCK_OLLAMA_PID=""
    fi

    kill "$STUDIO_PID" 2>/dev/null || true
    wait "$STUDIO_PID" 2>/dev/null || true
    STUDIO_PID=""
fi

echo ""
echo "=== 22. Sutra v9 (--libs, 20 Stdlib Libraries, catalog.json, /api/libraries, Site & Branding Assets) ==="
# ./sutra --libs (from repo root) matches all 16 stdlib/*.sutra files
LIBS_RC=0
LIBS_OUT="$(cd "$ROOT" && "$SUTRA" --libs 2>&1)" || LIBS_RC=$?
python3 - "$ROOT" "$LIBS_RC" "$LIBS_OUT" << 'PY' && pass "v9 ./sutra --libs lists all 20 sorted stdlib/*.sutra files" || { echo "  rc=$LIBS_RC out=$LIBS_OUT"; fail "v9 ./sutra --libs lists all 20 sorted stdlib/*.sutra files"; }
import os, sys
root, rc, out = sys.argv[1], int(sys.argv[2]), sys.argv[3].strip().splitlines()
expected = sorted(f for f in os.listdir(os.path.join(root, "stdlib")) if f.endswith(".sutra"))
assert rc == 0, rc
assert len(expected) == 21, expected
assert out == expected, (out, expected)
PY

# ./sutra --libs from /tmp (no stdlib/) fails cleanly with exit 1 and stderr
LIBS_MISS_RC=0
LIBS_MISS_ERR="$(cd "${TMPDIR:-/tmp}" && "$SUTRA" --libs 2>&1 >/dev/null)" || LIBS_MISS_RC=$?
[ "$LIBS_MISS_RC" -eq 1 ] && [ -n "$LIBS_MISS_ERR" ] && pass "v7 ./sutra --libs exits 1 with stderr outside repo" || { echo "  rc=$LIBS_MISS_RC err=[$LIBS_MISS_ERR]"; fail "v7 ./sutra --libs exits 1 with stderr outside repo"; }

# ./sutractl libs returns 16 libs
SLIBS_RC=0
SLIBS_OUT="$(cd "$ROOT" && "$ROOT/sutractl" libs 2>&1)" || SLIBS_RC=$?
python3 - "$ROOT" "$SLIBS_RC" "$SLIBS_OUT" << 'PY' && pass "v9 ./sutractl libs returns 20 stdlib files" || { echo "  rc=$SLIBS_RC out=$SLIBS_OUT"; fail "v9 ./sutractl libs returns 20 stdlib files"; }
import os, sys
root, rc, out = sys.argv[1], int(sys.argv[2]), sys.argv[3].strip().splitlines()
expected = sorted(f for f in os.listdir(os.path.join(root, "stdlib")) if f.endswith(".sutra"))
assert rc == 0, rc
assert len(out) == 21 and sorted(out) == expected, (out, expected)
PY

# stdlib/catalog.json validates and matches all 16 stdlib/*.sutra files
python3 - "$ROOT" << 'PY' && pass "v9 stdlib/catalog.json valid with 20 entries matching stdlib/*.sutra" || fail "v9 stdlib/catalog.json valid with 20 entries matching stdlib/*.sutra"
import json, os, sys
root = sys.argv[1]
cat = json.load(open(os.path.join(root, "stdlib", "catalog.json"), "r", encoding="utf-8"))
assert cat.get("ok") is True and cat.get("version") == "10.0.0", cat
libs = cat.get("libraries", [])
assert len(libs) == 21, len(libs)
disk = {f for f in os.listdir(os.path.join(root, "stdlib")) if f.endswith(".sutra")}
cat_files = {e["file"] for e in libs}
assert cat_files == disk, (cat_files ^ disk)
for e in libs:
    for k in ("name", "file", "category", "description", "example"):
        assert isinstance(e.get(k), str) and len(e[k]) > 0, (e, k)
    assert isinstance(e.get("capabilities"), list), e
    assert isinstance(e.get("exports"), list) and len(e["exports"]) > 0, e
PY

# Combined harness exercising all 10 new v7 stdlib libraries
cat > "$TMP/v7_all_10_libs.sutra" << EOF
allow screen
allow ai
allow quantum
allow hw
allow program "date"
use "$ROOT/stdlib/stats.sutra"
use "$ROOT/stdlib/data_structures.sutra"
use "$ROOT/stdlib/test.sutra"
use "$ROOT/stdlib/hash.sutra"
use "$ROOT/stdlib/time.sutra"
use "$ROOT/stdlib/ai.sutra"
use "$ROOT/stdlib/quantum.sutra"
use "$ROOT/stdlib/hardware.sutra"
use "$ROOT/stdlib/db.sutra"
use "$ROOT/stdlib/web.sutra"

do test_begin

# 1. stats.sutra
shared decimals t_xs size 4
set item 0 of t_xs to 10.0
set item 1 of t_xs to 20.0
set item 2 of t_xs to 30.0
set item 3 of t_xs to 40.0
do assert_near of (arr_sum of t_xs, 4), 100.0, 0.001, "stats sum"
do assert_near of (arr_mean of t_xs, 4), 25.0, 0.001, "stats mean"
do assert_near of (arr_var of t_xs, 4), 125.0, 0.001, "stats var"
do assert_near of (arr_min of t_xs, 4), 10.0, 0.001, "stats min"
do assert_near of (arr_max of t_xs, 4), 40.0, 0.001, "stats max"
do assert_near of (arr_range of t_xs, 4), 30.0, 0.001, "stats range"

# 2. data_structures.sutra
do stk_init
do stk_push of 10
do stk_push of 20
set sv to stk_size
do assert_eq of sv, 2, "stk size 2"
set sv to stk_pop
do assert_eq of sv, 20, "stk pop 20"
set sv to stk_pop
do assert_eq of sv, 10, "stk pop 10"
set sv to stk_size
do assert_eq of sv, 0, "stk size 0"
do q_init
do q_push of 5
do q_push of 9
set qv to q_size
do assert_eq of qv, 2, "q size 2"
set qv to q_pop
do assert_eq of qv, 5, "q pop 5"
set qv to q_pop
do assert_eq of qv, 9, "q pop 9"
set qv to q_size
do assert_eq of qv, 0, "q size 0"
shared list t_arr size 4
set item 0 of t_arr to 30
set item 1 of t_arr to 10
set item 2 of t_arr to 40
set item 3 of t_arr to 20
do sort_ints of t_arr, 4
do assert_eq of (item 0 of t_arr), 10, "sort first"
do assert_eq of (item 3 of t_arr), 40, "sort last"
do assert_eq of (lin_search of t_arr, 4, 30), 2, "lin search"
do assert_eq of (bin_search of t_arr, 4, 30), 2, "bin search"

# 3. hash.sutra (non-cryptographic)
do assert_eq of (checksum_sum of "ABC"), 198, "checksum ABC"
set h1 to fnv1a_64 of "sutra"
set h2 to fnv1a_64 of "sutra"
set h3 to fnv1a_64 of "Sutra"
do assert_eq of h1, h2, "fnv1a deterministic"
set hdiff to 0
if h1 is not h3:
    set hdiff to 1
do assert_true of hdiff, "fnv1a sensitive"
set d1 to djb2_hash of "sutra"
set d2 to djb2_hash of "sutra"
set d3 to djb2_hash of "Sutra"
do assert_eq of d1, d2, "djb2 deterministic"
set ddiff to 0
if d1 is not d3:
    set ddiff to 1
do assert_true of ddiff, "djb2 sensitive"

# 4. time.sutra
do assert_eq of (time_parse_ms of "12345"), 12345, "time parse"
set tnow to time_now_ms
set t_ok to 0
if tnow is more than 1000000000000:
    set t_ok to 1
do assert_true of t_ok, "time_now_ms epoch"
do timer_start
set tel to timer_elapsed_ms
set tel_ok to 0
if tel is at least 0:
    set tel_ok to 1
do assert_true of tel_ok, "timer_elapsed_ms >= 0"

# 5. ai.sutra
shared decimals t_va size 2
shared decimals t_vb size 2
set item 0 of t_va to 1.0
set item 1 of t_va to 2.0
set item 0 of t_vb to 4.0
set item 1 of t_vb to 6.0
do assert_near of (clip_dec of 1.5, 0.0, 1.0), 1.0, 0.001, "ai clip_dec"
do assert_near of (mse_loss of 3.0, 1.0), 4.0, 0.001, "ai mse_loss"
do assert_near of (l2_dist_sq of t_va, t_vb, 2), 25.0, 0.001, "ai l2_dist_sq"
do assert_near of (linear_step of 2.0, 3.0, 1.0), 7.0, 0.001, "ai linear_step"
do assert_near of (ai_dot of t_va, t_vb), 16.0, 0.001, "ai dot"
do assert_near of (ai_cosine of t_va, t_va), 1.0, 0.001, "ai cosine"
do assert_near of (ai_relu of -2.5), 0.0, 0.001, "ai relu"
do assert_near of (ai_sigmoid of 0.0), 0.5, 0.001, "ai sigmoid"

# 6. quantum.sutra
shared decimals t_qp size 4
set item 0 of t_qp to 0.5
set item 1 of t_qp to 0.0
set item 2 of t_qp to 0.0
set item 3 of t_qp to 0.5
do assert_eq of (q_is_close of 0.5, 0.5001, 0.001), 1, "q_is_close"
do assert_eq of (q_bell_valid of 0.5, 0.0, 0.0, 0.5, 0.001), 1, "q_bell_valid true"
do assert_eq of (q_bell_valid of 1.0, 0.0, 0.0, 0.0, 0.001), 0, "q_bell_valid false"
do assert_eq of (q_norm_ok of t_qp, 4, 0.001), 1, "q_norm_ok"

# 7. hardware.sutra
do assert_near of (pid_step of 10.0, 8.0, 2.0, 1.0, 0.5, 2.0), 15.0, 0.001, "hw pid_step"
do assert_near of (slew_limit of 0.0, 10.0, 3.0), 3.0, 0.001, "hw slew_limit"
do assert_near of (deadband of 0.05, 0.1), 0.0, 0.001, "hw deadband"
do assert_near of (pwm_clamp of 1.4, -1.0, 1.0), 1.0, 0.001, "hw pwm_clamp"
do assert_eq of (bit_is_set of 10, 3), 1, "hw bit set"
do assert_eq of (bit_is_set of 10, 2), 0, "hw bit clear"

# 8. db.sutra
do csv_escape_into of "a,\"b\""
show "csv_esc={csv_buf}"
do csv_row_int_str_int of 7, "hello, world", 99
show "csv_row={csv_buf}"

# 9. web.sutra
do html_tag_into of "p", "a < b & \"c\""
show "html_tag={web_buf}"
do json_pair_str of "msg", "hi \"sutra\""
show "json_str={web_buf}"
do json_pair_int of "code", 200
show "json_int={web_buf}"
do url_encode_into of "hello world/a=1&b~2"
show "url_enc={web_buf}"

set fails to test_report
show "FAILS={fails}"
EOF
V7_LIB_JSON="$("$SUTRA" --check-json "$TMP/v7_all_10_libs.sutra" 2>/dev/null || true)"
python3 - "$V7_LIB_JSON" << 'PY' && pass "v7 all 10 new stdlib libs --check-json ok:true" || { echo "  json: $V7_LIB_JSON"; fail "v7 all 10 new stdlib libs --check-json ok:true"; }
import json, sys
obj = json.loads(sys.argv[1])
assert obj == {"ok": True, "errors": []}, obj
PY
(cd "$TMP" && "$SUTRA" < v7_all_10_libs.sutra > v7_all_10_libs && chmod +x v7_all_10_libs && V7_LIB_OUT="$(./v7_all_10_libs)" && [[ "$V7_LIB_OUT" == *'csv_esc="a,""b"""'* && "$V7_LIB_OUT" == *'csv_row=7,"hello, world",99'* && "$V7_LIB_OUT" == *'html_tag=<p>a &lt; b &amp; &quot;c&quot;</p>'* && "$V7_LIB_OUT" == *'json_str="msg":"hi \"sutra\""'* && "$V7_LIB_OUT" == *'json_int="code":200'* && "$V7_LIB_OUT" == *'url_enc=hello%20world%2Fa%3D1%26b~2'* && "$V7_LIB_OUT" == *"0 failed"* && "$V7_LIB_OUT" == *"FAILS=0"* ]]) && pass "v7 all 10 new stdlib libs native execution (stats/ds/test/hash/time/ai/q/hw/db/web)" || { echo "  got: ${V7_LIB_OUT:-<error>}"; fail "v7 all 10 new stdlib libs native execution"; }

# Emit Section 22 live Studio checks (collected while sutra-studio was running)
if [ -s "$TMP/s22_studio.txt" ]; then
    while IFS= read -r line; do
        echo "$line"
        case "$line" in
            "PASS: "*) PASS=$((PASS + 1)) ;;
            "FAIL: "*) FAIL=$((FAIL + 1)) ;;
        esac
    done < "$TMP/s22_studio.txt"
else
    fail "v9 studio GET /api/libraries returns ok:true with 20 libs"
    fail "v7 studio POST /api/file/read opens stdlib/stats.sutra"
    fail "v7 studio GET /favicon.ico returns 200 image/svg+xml"
fi

# site/index.html JS syntax validation via Node.js
check_js_syntax "$ROOT/site/index.html" "$TMP/site_ui.js" "v7.2 site/index.html JS syntax validated via Node.js"

# Official branding assets exist and are non-empty
[ -s "$ROOT/site/sutra_logo.png" ] && [ -s "$ROOT/site/sutra_icon.png" ] && [ -s "$ROOT/assets/sutra_logo.png" ] && [ -s "$ROOT/assets/sutra_icon.png" ] && pass "v7 branding PNG assets present and non-empty (site/ & assets/)" || fail "v7 branding PNG assets present and non-empty (site/ & assets/)"

# Zero external CDN resource URLs in site/index.html and studio/ui/index.html
python3 - "$ROOT/site/index.html" "$ROOT/studio/ui/index.html" << 'PY' && pass "v7 zero external CDN URLs in site/index.html and studio/ui/index.html" || fail "v7 zero external CDN URLs in site/index.html and studio/ui/index.html"
import re, sys
pats = (
    r"<script[^>]+src=[\"']([^\"']+)",
    r"<link[^>]+href=[\"']([^\"']+)",
    r"<img[^>]+src=[\"']([^\"']+)",
    r"@import\s+url\(([^)]+)\)",
)
for path in sys.argv[1:]:
    txt = open(path, "r", encoding="utf-8").read()
    for pat in pats:
        for m in re.findall(pat, txt, re.I):
            assert not m.strip().strip("'\"").startswith(("http://", "https://", "//")), (path, m)
PY

echo ""
echo "=== 23. Sutra v7.1 Intelligence (for...step, Quick-Fix Hints, W001, Simple Logo) ==="

# Ascending strided for-loop
STEP_ASC="$(printf 'allow screen\nfor i from 0 to 10 step 2:\n    say i\n' | "$SUTRA" > "$TMP/step_asc" && chmod +x "$TMP/step_asc" && "$TMP/step_asc")"
[ "$STEP_ASC" = $'0\n2\n4\n6\n8\n10' ] && pass "v7.1 for ... from ... to ... step ascending" || { echo "  got: [$STEP_ASC]"; fail "v7.1 for ... from ... to ... step ascending"; }

# Countdown strided for-loop
STEP_DEC="$(printf 'allow screen\nfor j from 5 to 1 step -2:\n    say j\n' | "$SUTRA" > "$TMP/step_dec" && chmod +x "$TMP/step_dec" && "$TMP/step_dec")"
[ "$STEP_DEC" = $'5\n3\n1' ] && pass "v7.1 for ... from ... to ... step countdown" || { echo "  got: [$STEP_DEC]"; fail "v7.1 for ... from ... to ... step countdown"; }

# Read-only keep guard in for-loop
expect_compile_fail "v7.1 for rejects reassigning read-only keep var" $'allow screen\nkeep k as 1\nfor k from 1 to 3:\n    say k' "read-only"

# Stdlib missing-import quick-fix hints
python3 - "$SUTRA" << 'PY' && pass "v7.1 stdlib quick-fix hints (math/test/web/os)" || fail "v7.1 stdlib quick-fix hints (math/test/web/os)"
import json, subprocess, sys
sutra = sys.argv[1]
cases = [
    ('allow screen\nsay gcd_of of 12, 8\n', 'stdlib/math.sutra'),
    ('allow screen\ndo assert_eq of 1, 1, "ok"\n', 'stdlib/test.sutra'),
    ('allow screen\ndo url_encode_into of "a b"\n', 'stdlib/web.sutra'),
    ('allow os\nset n to os_list_dir of "."\n', 'stdlib/os.sutra'),
]
for src, want in cases:
    out = subprocess.check_output([sutra, "--check-json"], input=src, text=True)
    d = json.loads(out)
    assert d["ok"] is False, (src, d)
    assert any(want in e.get("hint", "") for e in d["errors"]), (src, d)
PY

# Python/JS/C newcomer keyword & punctuation hints
python3 - "$SUTRA" << 'PY' && pass "v7.1 Python/JS/C keyword and punctuation hints" || fail "v7.1 Python/JS/C keyword and punctuation hints"
import json, subprocess, sys
sutra = sys.argv[1]
src = 'import "x.sutra"\ndef f:\n    return 1\nelif 1 is 1:\n    echo "a"\nlet x = 5;\n'
out = subprocess.check_output([sutra, "--check-json"], input=src, text=True)
d = json.loads(out)
assert d["ok"] is False, d
hints = " | ".join(e.get("hint", "") for e in d["errors"])
for needle in ('use "path/file.sutra"', 'to <name> with <arg>:', 'give back <expr>', 'otherwise when <cond>:', 'say <value>', 'set <name> to <value>', "set x to y"):
    assert needle in hints, (needle, hints)
PY

# W001 unused local warning keeps ok:true and exits 0 in human --check mode
python3 - "$SUTRA" << 'PY' && pass "v7.1 W001 unused local warning keeps ok:true and exit 0" || fail "v7.1 W001 unused local warning keeps ok:true and exit 0"
import json, subprocess, sys
sutra = sys.argv[1]
src = 'allow screen\nset unused_var to 42\nset _skip to 7\nset used_var to 10\nsay used_var\n'
out = subprocess.check_output([sutra, "--check-json"], input=src, text=True)
d = json.loads(out)
assert d["ok"] is True, d
assert len(d["errors"]) == 1, d
e = d["errors"][0]
assert e["severity"] == "warning" and e["code"] == "W001" and "unused_var" in e["message"], e
r = subprocess.run([sutra, "--check"], input=src, text=True, capture_output=True)
assert r.returncode == 0 and "[W001]" in r.stderr, (r.returncode, r.stderr)
PY

# Simplified S+line SVG emblem present in Studio UI and favicon route
python3 - "$ROOT/studio/ui/index.html" "$ROOT/studio/sutra_studio.sutra" << 'PY' && pass "v7.1 simplified S+line emblem in Studio UI & /favicon.ico" || fail "v7.1 simplified S+line emblem in Studio UI & /favicon.ico"
import sys
ui = open(sys.argv[1], "r", encoding="utf-8").read()
srv = open(sys.argv[2], "r", encoding="utf-8").read()
assert 'line x1="3.5" y1="16" x2="28.5" y2="16"' in ui, "missing unified toolbar S-line"
assert "line x1='3.5' y1='16' x2='28.5' y2='16'" in srv, "missing /favicon.ico S-line"
PY


echo ""
echo "=== 24. Sutra v7.2.0 (ARM64 Int Math, High-DPI Assets, PWA, Studio UI, Hygiene) ==="

# Expanded ARM64 ELF64 integer variables, plus/minus, and signed itoa64 opcodes
python3 - "$TMP/a12.arm64" << 'PY' && pass "v7.2 ARM64 ELF64 emits add/sub/bl/udiv/msub/itoa64 opcodes" || fail "v7.2 ARM64 ELF64 emits add/sub/bl/udiv/msub/itoa64 opcodes"
import struct, sys
b = open(sys.argv[1], "rb").read()
words = [struct.unpack_from("<I", b, off)[0] for off in range(0x78, len(b) - 3, 4)]
assert 0xd11403ff in words, "missing sub sp, sp, #1280"
assert 0x8b010000 in words, "missing add x0, x0, x1"
assert 0xcb010000 in words, "missing sub x0, x0, x1"
assert any((w & 0xff000000) == 0x94000000 for w in words), "missing bl itoa64"
assert any((w & 0xffe0fc00) == 0x9ac00800 for w in words), "missing udiv"
assert any((w & 0xffe08000) == 0x9b008000 for w in words), "missing msub"
assert 0xd65f03c0 in words, "missing ret"
PY

# High-DPI branding assets (SVG master + 512 light/dark + 192 + 512 maskable)
python3 - "$ROOT" << 'PY' && pass "v7.2 high-DPI branding assets (SVG, 512 light/dark, 192, 512 maskable)" || fail "v7.2 high-DPI branding assets (SVG, 512 light/dark, 192, 512 maskable)"
import os, struct, sys
root = sys.argv[1]
def png_size(p):
    d = open(p, "rb").read(24)
    assert d[:8] == b"\x89PNG\r\n\x1a\n"
    return struct.unpack(">II", d[16:24])
for d in ("assets", "site"):
    assert os.path.getsize(os.path.join(root, d, "sutra_logo.svg")) > 100
    assert png_size(os.path.join(root, d, "sutra_logo.png")) == (512, 512)
    assert png_size(os.path.join(root, d, "sutra_logo_dark.png")) == (512, 512)
    assert png_size(os.path.join(root, d, "sutra_icon_192.png")) == (192, 192)
    assert png_size(os.path.join(root, d, "sutra_icon_512.png")) == (512, 512)
PY

# PWA manifest.json, sw.js, and studio.html validity
python3 - "$ROOT" << 'PY' && pass "v7.2 PWA manifest.json, sw.js, and studio.html valid" || fail "v7.2 PWA manifest.json, sw.js, and studio.html valid"
import json, os, sys
root = sys.argv[1]
m = json.load(open(os.path.join(root, "site", "manifest.json"), "r", encoding="utf-8"))
assert m["display"] == "standalone" and m["start_url"] == "./studio.html", m
purposes = {ic.get("sizes"): ic.get("purpose") for ic in m["icons"]}
assert purposes.get("192x192") == "any" and purposes.get("512x512") == "maskable", purposes
sw = open(os.path.join(root, "site", "sw.js"), "r", encoding="utf-8").read()
assert "sutra-v10.0.0" in sw and "./studio.html" in sw and "./playground.html" in sw and "./sutra.wasm" in sw
st = open(os.path.join(root, "site", "studio.html"), "r", encoding="utf-8").read()
assert 'href="manifest.json"' in st and "serviceWorker.register" in st
PY
check_js_syntax "$ROOT/site/studio.html" "$TMP/site_studio.js" "v7.2 site/studio.html JS syntax validated"

# Studio UI v7.2 features (Command Palette, rsDefs, mobile quick-insert, autosave, status bar)
python3 - "$ROOT/studio/ui/index.html" << 'PY' && pass "v7.2 Studio UI has Ctrl+K palette, rsDefs, quick-insert bar, autosave" || fail "v7.2 Studio UI has Ctrl+K palette, rsDefs, quick-insert bar, autosave"
import sys
ui = open(sys.argv[1], "r", encoding="utf-8").read()
for needle in ('id="dlgCmd"', 'closedby="any"', 'id="rsDefs"', 'id="mobileSyntaxBar"', 'sutra_studio_drafts_v1', 'sutra_studio_splits_v1', 'id="sbTarget"', 'id="sbDiag"', 'id="sbCompileMs"', 'insertUseForLibrary(lib)'):
    assert needle in ui, needle
PY

# Installers present for all 6 platforms (incl. install/ios/INSTALL.md & OrbStack/Colima auto-detect)
python3 - "$ROOT" << 'PY' && pass "v7.2 6-platform installers & site OS auto-detection present" || fail "v7.2 6-platform installers & site OS auto-detection present"
import os, sys
root = sys.argv[1]
assert os.path.isfile(os.path.join(root, "install", "ios", "INSTALL.md"))
mac = open(os.path.join(root, "install", "macos", "install_macos.sh"), "r", encoding="utf-8").read()
assert "OrbStack" in mac and "Colima" in mac and "Docker" in mac
idx = open(os.path.join(root, "site", "index.html"), "r", encoding="utf-8").read()
for k in ('data-os="linux"', 'data-os="windows"', 'data-os="macos"', 'data-os="chromeos"', 'data-os="android"', 'data-os="ios"', "detectOS()", "beforeinstallprompt"):
    assert k in idx, k
PY

# Zero leftover Clovia / Stitch / Antigravity / Claude strings in repo text files
python3 - "$ROOT" << 'PY' && pass "v7.2 zero Clovia/Stitch/Antigravity/Claude leaks in repo files" || fail "v7.2 zero Clovia/Stitch/Antigravity/Claude leaks in repo files"
import os, re, sys
root = sys.argv[1]
pat = re.compile(r"\b(clovia|stitch|antigravity|claude)\b", re.I)
skip_dirs = {".git", "build", "dist", "seed", "__pycache__"}
skip_ext = {".png", ".jpg", ".jpeg", ".zip", ".gz", ".bin", ".o", ".so"}
hits = []
for dp, dns, fns in os.walk(root):
    dns[:] = [d for d in dns if d not in skip_dirs]
    for fn in fns:
        if fn in ("sutra", "sutra-studio", "run_tests.sh") or os.path.splitext(fn)[1].lower() in skip_ext:
            continue
        fp = os.path.join(dp, fn)
        try:
            txt = open(fp, "r", encoding="utf-8").read()
        except Exception:
            continue
        if pat.search(txt):
            hits.append(os.path.relpath(fp, root))
assert not hits, hits
PY

echo ""
echo "=== 25. Sutra v8.0.0 (Text/List Core, Verilog MAC+TB, ARM64 CF, WASM Playground, AI Sandbox) ==="

# 1. Text concatenation, shared list of text, for each, and expression interpolation
cat > "$TMP/v8_core.sutra" << 'EOF'
allow screen
shared list of text msgs size 2
set first to "Sutra"
set last to "v8"
set item 0 of msgs to (first plus " " plus last)
set item 1 of msgs to ("Zero" plus " deps")
set a to 17
set b to 25
for each m in msgs:
    say m
say "Sum={a plus b} Diff={b minus a} Prod={a times 3}"
say "Join={first plus last}"
EOF
V8_CORE_OUT="$("$SUTRA" < "$TMP/v8_core.sutra" > "$TMP/v8_core" && chmod +x "$TMP/v8_core" && "$TMP/v8_core")"
[ "$V8_CORE_OUT" = $'Sutra v8\nZero deps\nSum=42 Diff=8 Prod=51\nJoin=Sutrav8' ] && pass "v8.0 text plus concat, shared list of text, expression interpolation" || { echo "  got: [$V8_CORE_OUT]"; fail "v8.0 text plus concat, shared list of text, expression interpolation"; }

# 2. for / for each loop variable collision with shared variable
expect_compile_fail "v8.0 for rejects loop var colliding with shared var" $'allow screen\nshared total\nfor total from 1 to 3:\n    say total' "collides with shared variable"

# 3. P0 fix: sutractl check (human & JSON) passes with exit 0 and ok:true on W001 warnings
cat > "$TMP/v8_warn.sutra" << 'EOF'
allow screen
set unused_v8 to 9
say "ok"
EOF
SUTRA_WARN_JSON="$("$ROOT/sutractl" check --json "$TMP/v8_warn.sutra" 2>/dev/null)" && SUTRA_WARN_JSON_RC=0 || SUTRA_WARN_JSON_RC=$?
SUTRA_WARN_HUMAN="$("$ROOT/sutractl" check "$TMP/v8_warn.sutra" 2>&1)" && SUTRA_WARN_HUMAN_RC=0 || SUTRA_WARN_HUMAN_RC=$?
python3 - "$SUTRA_WARN_JSON" "$SUTRA_WARN_JSON_RC" "$SUTRA_WARN_HUMAN" "$SUTRA_WARN_HUMAN_RC" << 'PY' && pass "v8.0 sutractl check keeps W001 warning ok:true and exit 0" || fail "v8.0 sutractl check keeps W001 warning ok:true and exit 0"
import json, sys
j_txt, j_rc, h_txt, h_rc = sys.argv[1], int(sys.argv[2]), sys.argv[3], int(sys.argv[4])
d = json.loads(j_txt)
assert j_rc == 0 and d.get("ok") is True, (j_rc, d)
assert any(e.get("severity") == "warning" and e.get("code") == "W001" for e in d.get("errors", [])), d
assert h_rc == 0 and "W001" in h_txt, (h_rc, h_txt)
PY

# 4. Verilog MAC array RTL + auto-generated testbench
"$SUTRA" < "$ROOT/apps/14_chip_mac_array.sutra" > "$TMP/mac_array.v"
sed 's/^target verilog$/target verilog_tb/' "$ROOT/apps/14_chip_mac_array.sutra" | "$SUTRA" > "$TMP/mac_array_tb.v"
python3 - "$TMP/mac_array.v" "$TMP/mac_array_tb.v" << 'PY' && pass "v8.0 Verilog MAC array multi-bit/bitwise/FSM + auto _tb.v" || fail "v8.0 Verilog MAC array multi-bit/bitwise/FSM + auto _tb.v"
import sys
rtl = open(sys.argv[1], "r", encoding="utf-8").read()
tb = open(sys.argv[2], "r", encoding="utf-8").read()
for tok in ("module mac_array_4lane(", "input wire [7:0] a0;", "output reg [31:0] acc;", "localparam [1:0] IDLE", "^", "&", "|", "<<", ">>", "fsm_state <= COMPUTE;"):
    assert tok in rtl, tok
for tok in ("`timescale", "module mac_array_4lane_tb;", "mac_array_4lane dut", "$display", "$finish"):
    assert tok in tb, tok
PY

# 5. Expanded ARM64 control flow & actions opcode/branch check
cat > "$TMP/cf_arm64.sutra" << 'EOF'
target arm64
allow screen
to mul_add with x, y, z:
    set p to x times y
    set r to p plus z
    give back r
set total to 0
for i from 1 to 5:
    when i is 3:
        set total to total plus 10
    otherwise:
        set total to total plus i
set k to 0
while k is less than 3:
    set k to k plus 1
set ans to mul_add of total, k, 1
say ans
EOF
"$SUTRA" < "$TMP/cf_arm64.sutra" > "$TMP/cf.arm64"
python3 - "$TMP/cf.arm64" << 'PY' && pass "v8.0 ARM64 emits mul/cmp/b.cond/b/bl/stp/ldp/ret with valid branch targets" || fail "v8.0 ARM64 emits mul/cmp/b.cond/b/bl/stp/ldp/ret with valid branch targets"
import struct, sys
b = open(sys.argv[1], "rb").read()
assert b[:4] == b"\x7fELF" and struct.unpack_from("<H", b, 18)[0] == 183
words = [struct.unpack_from("<I", b, off)[0] for off in range(0x78, len(b) - 3, 4)]
n = len(words)
assert any((w & 0xffe0fc00) == 0x9b007c00 for w in words), "missing mul"
assert any((w & 0xffe0001f) == 0xeb00001f for w in words), "missing cmp"
assert any((w & 0xff000010) == 0x54000000 for w in words), "missing b.cond"
assert any((w & 0xfc000000) == 0x14000000 for w in words), "missing b"
assert any((w & 0xfc000000) == 0x94000000 for w in words), "missing bl"
assert 0xa9bf7bfd in words, "missing stp x29, x30, [sp, #-16]!"
assert 0xa8c17bfd in words, "missing ldp x29, x30, [sp], #16"
assert 0xd65f03c0 in words, "missing ret"
for i, w in enumerate(words):
    if (w & 0x7c000000) == 0x14000000:
        imm = w & 0x03ffffff
        if imm & 0x02000000: imm -= 0x04000000
        assert 0 <= i + imm < n, (i, imm, n)
    elif (w & 0xff000010) == 0x54000000:
        imm = (w >> 5) & 0x7ffff
        if imm & 0x40000: imm -= 0x80000
        assert 0 <= i + imm < n, (i, imm, n)
PY

# 6. Universal self-hosted site/sutra.wasm matches fresh compile & exports work
"$SUTRA" < "$ROOT/src/sutra_vm_wasm.sutra" > "$TMP/sutra_check.wasm"
cmp "$ROOT/site/sutra.wasm" "$TMP/sutra_check.wasm" && pass "v8.0 site/sutra.wasm matches fresh compile of src/sutra_vm_wasm.sutra" || fail "v8.0 site/sutra.wasm matches fresh compile of src/sutra_vm_wasm.sutra"
if command -v node >/dev/null 2>&1; then
    node -e '
      const fs = require("fs");
      const b = fs.readFileSync(process.argv[1]);
      if (!WebAssembly.validate(b)) process.exit(1);
      const e = new WebAssembly.Instance(new WebAssembly.Module(b)).exports;
      if (Object.keys(e).length !== 31) process.exit(1);
      if (e.sutra_mac4(2n,3n,4n,5n,6n,7n,8n,9n) !== 110n) process.exit(1);
      if (e.sutra_fib(20n) !== 6765n) process.exit(1);
      if (e.sutra_fact(10n) !== 3628800n) process.exit(1);
      if (e.sutra_cap_check(1n, 0n, 1n) !== 1n) process.exit(1);
      if (e.sutra_cap_check(1n, 1n, 1n) !== 0n) process.exit(1);
    ' "$ROOT/site/sutra.wasm" && pass "v8.0 site/sutra.wasm 31 exports verified in Node.js" || fail "v8.0 site/sutra.wasm 31 exports verified in Node.js"
else
    python3 - "$ROOT/site/sutra.wasm" << 'PY' && pass "v8.0 site/sutra.wasm header valid (Python fallback, node absent)" || fail "v8.0 site/sutra.wasm header valid"
import sys
b = open(sys.argv[1], "rb").read()
assert b[:8] == b"\x00asm\x01\x00\x00\x00" and len(b) > 500
PY
fi

# 7. Browser Playground JS syntax & zero external CDN URLs
check_js_syntax "$ROOT/site/playground.html" "$TMP/site_playground.js" "v8.0 site/playground.html JS syntax validated"
python3 - "$ROOT/site/playground.html" << 'PY' && pass "v8.0 site/playground.html has zero external CDN URLs" || fail "v8.0 site/playground.html has zero external CDN URLs"
import re, sys
txt = open(sys.argv[1], "r", encoding="utf-8").read()
for pat in (r"<script[^>]+src=[\"']([^\"']+)", r"<link[^>]+href=[\"']([^\"']+)", r"<img[^>]+src=[\"']([^\"']+)"):
    for m in re.findall(pat, txt, re.I):
        assert not m.strip().strip("'\"").startswith(("http://", "https://", "//")), m
PY

# 8. AI Agent Sandbox showcase app
V8_SB_OUT="$("$SUTRA" < "$ROOT/apps/15_ai_agent_sandbox.sutra" > "$TMP/app15" && chmod +x "$TMP/app15" && "$TMP/app15")"
[[ "$V8_SB_OUT" == *"Agent MAC4 score=110 total=120"* && "$V8_SB_OUT" == *"Checks: screen=1 file=0 override=0"* ]] && pass "v8.0 apps/15_ai_agent_sandbox.sutra native execution" || { echo "  got: [$V8_SB_OUT]"; fail "v8.0 apps/15_ai_agent_sandbox.sutra native execution"; }


echo ""
echo "=== 26. Sutra v9.0.0 (Cross-OS/Kernel, Threads/AVX2/mmap, GPU AST, LLM, Media, Crypto, Cyber) ==="

# 1. allow all + deny override + 0x hex + bitwise ops
V9_BW_OUT="$("$SUTRA" > "$TMP/v9_bw" << 'EOF' && chmod +x "$TMP/v9_bw" && "$TMP/v9_bw"
allow all
set a to 0xF0
set b to 0x3C
say (a bit_and b)
say (a bit_or b)
say (a bit_xor b)
say (0x0A shift_left 2)
say (0x50 shift_right 2)
say ((bit_not 0) bit_and 0xFF)
EOF
)"
[ "$V9_BW_OUT" = $'48\n252\n204\n40\n20\n255' ] && pass "v9.0 allow all + 0x hex + native bitwise ops" || { echo "  got: [$V9_BW_OUT]"; fail "v9.0 allow all + 0x hex + native bitwise ops"; }
expect_compile_fail "v9.0 deny file overrides allow all" $'allow all\ndeny file "secret.txt"\nwrite "x" to file "secret.txt"' "BLOCKED:"

# 2. Cross-OS & bare-metal emitters (win64 PE32+, macos_arm64, macos_x64, freestanding Multiboot2)
printf 'target win64\nallow screen\nsay "Win64 OK"\n' | "$SUTRA" > "$TMP/v9.exe"
printf 'target macos_arm64\nallow screen\nsay "MacARM OK"\n' | "$SUTRA" > "$TMP/v9_arm64.macho"
printf 'target macos_x64\nallow screen\nsay "MacX64 OK"\n' | "$SUTRA" > "$TMP/v9_x64.macho"
printf 'target freestanding\nallow all\nsay "Kernel OK"\n' | "$SUTRA" > "$TMP/v9_kernel.elf"
python3 - "$TMP/v9.exe" "$TMP/v9_arm64.macho" "$TMP/v9_x64.macho" "$TMP/v9_kernel.elf" << 'PY' && pass "v9.0 PE32+ win64, Mach-O macos_arm64/x64, and Multiboot2 freestanding headers valid" || fail "v9.0 cross-OS/freestanding headers"
import struct, sys
pe, ma, mx, ke = [open(p, "rb").read() for p in sys.argv[1:]]
assert pe[:2] == b"MZ"
pe_off = struct.unpack_from("<I", pe, 60)[0]
assert pe[pe_off:pe_off+4] == b"PE\x00\x00"
mach, nsec = struct.unpack_from("<HH", pe, pe_off+4)
opt_magic = struct.unpack_from("<H", pe, pe_off+24)[0]
assert (mach, nsec, opt_magic) == (0x8664, 3, 0x20B) and b"KERNEL32.DLL" in pe
assert struct.unpack_from("<II", ma, 0) == (0xFEEDFACF, 0x0100000C) and b"/usr/lib/dyld" in ma
assert struct.unpack_from("<II", mx, 0) == (0xFEEDFACF, 0x01000007) and b"/usr/lib/dyld" in mx
assert ke[:4] == b"\x7fELF" and ke[4] == 1 and struct.unpack_from("<H", ke, 18)[0] == 3
assert b"\x0f\x05" not in ke
mb_idx = ke.find(struct.pack("<I", 0xE85250D6))
assert mb_idx >= 0
magic, arch, hlen, csum = struct.unpack_from("<IIII", ke, mb_idx)
assert ((magic + arch + hlen + csum) & 0xFFFFFFFF) == 0
PY

# 3. spawn/join multi-threading + zero-copy mmap file + AVX2 dot
printf "SUTRA-V9-MMAP!" > "$TMP/v9_mmap.txt"
"$SUTRA" > "$TMP/v9_p2" << EOF && chmod +x "$TMP/v9_p2"
allow os
allow hw
allow ai
allow file "$TMP/v9_mmap.txt"
to sum_to with n:
    set acc to 0
    for i from 1 to n:
        increase acc by i
    give back acc
spawn sum_to with 100 into t1
spawn sum_to with 200 into t2
join t1 into r1
join t2 into r2
say r1
say r2
mmap file "$TMP/v9_mmap.txt" into mp, mn
say mn
say peek8 mp
say peek8 (mp plus 13)
munmap file mp, mn
shared decimals av size 7
shared decimals bv size 7
set k to 0
while k is less than 7:
    set item k of av to (decimal of (k plus 1))
    set item k of bv to 0.5
    increase k by 1
say dot of av, bv
EOF
V9_P2_OUT="$("$TMP/v9_p2")"
[ "$V9_P2_OUT" = $'5050\n20100\n14\n83\n33\n14' ] && pass "v9.0 spawn/join threads + mmap/peek8/munmap + AVX2 dot" || { echo "  got: [$V9_P2_OUT]"; fail "v9.0 spawn/join + mmap + AVX2 dot"; }
expect_compile_fail "v9.0 mmap blocked without permission" "mmap file \"$TMP/v9_mmap.txt\" into p, n" "BLOCKED:"

# 4. Real AST/K-IR lowering in target cuda and target wgsl
CUDA_A="$(printf 'allow ai\ntarget cuda\nto saxpy with a, x, y:\n    set r to (a times x) plus y\n    give back r\n' | "$SUTRA")"
CUDA_B="$(printf 'allow ai\ntarget cuda\nto sq_cap with v:\n    set q to v times v\n    if q is more than 9:\n        give back 9\n    otherwise:\n        give back q\n' | "$SUTRA")"
WGSL_A="$(printf 'allow ai\ntarget wgsl\nto saxpy with a, x, y:\n    set r to (a times x) plus y\n    give back r\n' | "$SUTRA")"
python3 - "$CUDA_A" "$CUDA_B" "$WGSL_A" << 'PY' && pass "v9.0 real AST/K-IR GPU codegen (CUDA + WGSL distinct outputs)" || fail "v9.0 GPU AST codegen"
import sys
ca, cb, wa = sys.argv[1:]
assert "void saxpy" in ca and "(a * x) + y" in ca and "sutra_matmul" not in ca
assert "void sq_cap" in cb and "if (q > 9)" in cb and "else {" in cb and ca != cb
assert "fn saxpy" in wa and "(a * x) + y" in wa and "sutra_relu" not in wa
PY

# 5. Pure-Sutra LLM trainer + SLLM & GGUF v3 checkpoint verification
APP16_OUT="$("$SUTRA" < "$ROOT/apps/16_mini_llm_train.sutra" > "$TMP/app16" && chmod +x "$TMP/app16" && "$TMP/app16")"
python3 - "$APP16_OUT" << 'PY' && pass "v9.0 apps/16_mini_llm_train.sutra (BPE, AdamW, SLLM, GGUF v3)" || { echo "  got: [$APP16_OUT]"; fail "v9.0 apps/16_mini_llm_train.sutra"; }
import struct, sys
out = sys.argv[1]
assert "bpe_roundtrip (11): the cat sat" in out, out
assert "ckpt_ok: 1" in out and "pred_match: 0 == 0" in out, out
sllm = open("/tmp/sutra_mini_llm.sllm", "rb").read()
gguf = open("/tmp/sutra_mini_llm.gguf", "rb").read()
assert sllm[:4] == b"SLLM" and gguf[:4] == b"GGUF" and struct.unpack_from("<I", gguf, 4)[0] == 3
PY
rm -f /tmp/sutra_mini_llm.sllm /tmp/sutra_mini_llm.gguf

# 6. Pure-Sutra 3D media renderer + PNG/BMP/PPM/Y4M validation
APP17_OUT="$("$SUTRA" < "$ROOT/apps/17_3d_video_renderer.sutra" > "$TMP/app17" && chmod +x "$TMP/app17" && "$TMP/app17")"
python3 - "$APP17_OUT" << 'PY' && pass "v9.0 apps/17_3d_video_renderer.sutra (PNG CRC/zlib, BMP, PPM, 60f Y4M)" || { echo "  got: [$APP17_OUT]"; fail "v9.0 apps/17_3d_video_renderer.sutra"; }
import struct, sys, zlib
png = open("/tmp/sutra_cube_frame0.png", "rb").read()
assert png[:8] == b"\x89PNG\r\n\x1a\n"
off, idat = 8, b""
while off < len(png):
    n = struct.unpack(">I", png[off:off+4])[0]
    ct = png[off+4:off+8]
    dat = png[off+8:off+8+n]
    assert struct.unpack(">I", png[off+8+n:off+12+n])[0] == (zlib.crc32(ct + dat) & 0xFFFFFFFF)
    if ct == b"IDAT": idat += dat
    off += 12 + n
assert len(zlib.decompress(idat)) == 48 * (1 + 64 * 4)
assert open("/tmp/sutra_cube_frame0.bmp", "rb").read()[:2] == b"BM"
assert open("/tmp/sutra_cube_frame0.ppm", "rb").read().startswith(b"P6\n64 48\n255\n")
y4m = open("/tmp/sutra_cube.y4m", "rb").read()
parts = y4m.split(b"FRAME\n")
assert y4m.startswith(b"YUV4MPEG2 W64 H48 F30:1") and len(parts) == 61 and len(set(parts[1:])) >= 50
PY
rm -f /tmp/sutra_cube.y4m /tmp/sutra_cube_frame0.png /tmp/sutra_cube_frame0.bmp /tmp/sutra_cube_frame0.ppm

# 7. Crypto NIST/RFC vectors + TCP/UDP timeout sockets + defensive cyber suite
APP18_OUT="$("$SUTRA" < "$ROOT/apps/18_sec_audit_suite.sutra" > "$TMP/app18" && chmod +x "$TMP/app18" && "$TMP/app18")"
python3 - "$APP18_OUT" << 'PY' && pass "v9.0 apps/18_sec_audit_suite.sutra (loopback, ELF64, strings, secrets, SHA-256, HMAC)" || { echo "  got: [$APP18_OUT]"; fail "v9.0 apps/18_sec_audit_suite.sutra"; }
import hashlib, hmac, sys
out = sys.argv[1]
assert "remote_rejected: -2" in out and "loopback_port_1: 0" in out, out
assert "elf_ok: 1 machine: 62" in out and "strings_found: " in out and "strings_found: 0" not in out, out
assert "clean_hits: 0" in out and "synth_hits: 2" in out, out
assert hashlib.sha256(b"abc").hexdigest() in out, out
assert hmac.new(b"Jefe", b"what do ya want for nothing?", hashlib.sha256).hexdigest() in out, out
PY

# ChaCha20 RFC 8439 + Base64 + Hex + live HTTP security header audit & PE32+ inspection
python3 - "$SUTRA" "$TMP" << 'PY' && pass "v9.0 ChaCha20 RFC 8439, Base64/Hex, HTTP header audit, PE32+ inspection" || fail "v9.0 crypto/cyber extra checks"
import os, socket, subprocess, sys, threading
sutra, tmp = sys.argv[1], sys.argv[2]
srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
srv.bind(("127.0.0.1", 0))
port = srv.getsockname()[1]
srv.listen(2)
def serve():
    for _ in range(2):
        c, _ = srv.accept()
        c.recv(1024)
        c.sendall(b"HTTP/1.0 200 OK\r\nContent-Security-Policy: default-src 'self'\r\nX-Content-Type-Options: nosniff\r\nReferrer-Policy: no-referrer\r\n\r\n")
        c.close()
    srv.close()
threading.Thread(target=serve, daemon=True).start()
pe_path = os.path.join(tmp, "v9.exe")
code = f"""allow net
allow hw
allow os
allow file "{pe_path}"
use "stdlib/crypto.sutra"
use "stdlib/cyber.sutra"
do crypto_b64_encode of "foobar"
say crypto_b64_out
do crypto_hex_encode of "Sutra"
say crypto_hex_out
set k to 0
while k is less than 32:
    set item k of crypto_cc_key to k
    increase k by 1
set n to 0
while n is less than 12:
    set item n of crypto_cc_nonce to 0
    increase n by 1
set item 7 of crypto_cc_nonce to 0x4a
do crypto_chacha20_block of 1
do crypto_hex_encode of crypto_keystream
say crypto_hex_out
say cyber_check_local_port of "127.0.0.1", {port}, 1000
say cyber_audit_http_headers of "127.0.0.1", {port}, "/", 1000
mmap file "{pe_path}" into wp, wn
say cyber_inspect_pe32p of wp, wn
say cyber_bin_machine
munmap file wp, wn
"""
b = subprocess.run([sutra], input=code.encode(), stdout=subprocess.PIPE, stderr=subprocess.PIPE)
assert b.returncode == 0, b.stderr.decode()
exe = os.path.join(tmp, "v9_cc")
open(exe, "wb").write(b.stdout); os.chmod(exe, 0o755)
lines = subprocess.check_output([exe]).decode().splitlines()
assert lines[0] == "Zm9vYmFy", lines
assert lines[1] == "5375747261", lines
assert lines[2] == "224f51f3401bd9e12fde276fb8631ded8c131f823d2c06e27e4fcaec9ef3cf788a3b0aa372600a92b57974cded2b9334794cba40c63e34cdea212c4cf07d41b7", lines
assert lines[3:] == ["1", "3", "1", "34404"], lines
PY

echo ""
echo "=== 27. Sutra v10.0.0 (ARM64/macOS Parity, Rich HTML, Hints, fmt/new, TLS 1.3 Crypto, Unified Logo & UI) ==="

# 1. ARM64 & macOS ARM64 div/rem/bitwise/shared-list opcodes
python3 - "$SUTRA" << 'PY' && pass "v10.0 ARM64 + macOS ARM64 emit sdiv/msub/bitwise/shared-list opcodes" || fail "v10.0 ARM64 + macOS ARM64 emit sdiv/msub/bitwise/shared-list opcodes"
import struct, subprocess, sys
sutra = sys.argv[1]
prog = (
    "target arm64\nallow screen\nshared list arr size 8\n"
    "set item 0 of arr to 40\nset item 1 of arr to 2\n"
    "set x to (item 0 of arr) plus (item 1 of arr)\nsay x\n"
    "set q to 29 divided by 4\nset r to 29 remainder 4\nsay q\nsay r\n"
    "set ba to 15 bit_and 6\nset bo to 8 bit_or 4\nset bx to 12 bit_xor 5\n"
    "set sl to 3 shift_left 2\nset sr to 16 shift_right 2\n"
    "say ba\nsay bo\nsay bx\nsay sl\nsay sr\n"
)
for tgt, base, magic in [("arm64", 0x78, None), ("macos_arm64", 0x1000, 0xfeedfacf)]:
    b = subprocess.check_output([sutra], input=prog.replace("target arm64", f"target {tgt}").encode())
    if magic is not None:
        assert struct.unpack_from("<I", b, 0)[0] == magic, tgt
    else:
        assert struct.unpack_from("<H", b, 18)[0] == 183, tgt
    words = [struct.unpack_from("<I", b, off)[0] for off in range(base, len(b) - 3, 4)]
    for op in (0xd11403ff, 0x910003fc, 0x9ac10c00, 0x9b018040, 0x8a010000, 0xaa010000, 0xca010000, 0x9ac12000, 0x9ac12400, 0xf823684f, 0xf8636840, 0xf8636841):
        assert op in words, f"{tgt} missing 0x{op:08x}"
PY

# 2. Rich target html UI controls + CSS hook + HTML escaping
python3 - "$SUTRA" << 'PY' && pass "v10.0 target html supports input/select/list/table/image/style" || fail "v10.0 target html supports input/select/list/table/image/style"
import subprocess, sys
prog = (
    'target html\nallow screen\nui page "Sutra v10 <UI>":\n'
    '    ui heading "Panel"\n'
    '    ui text "Clean UI"\n'
    '    ui state cnt to 0\n'
    '    ui input q "Search..."\n'
    '    ui select mode "light,dark"\n'
    '    ui list "A,B,C"\n'
    '    ui table "Col1,Col2|x,y"\n'
    '    ui image "sutra_logo.png" "Logo"\n'
    '    ui style ".card{max-width:500px}"\n'
    '    ui button "Go" adds 1 to cnt\n'
)
out = subprocess.check_output([sys.argv[1]], input=prog.encode()).decode()
for needle in ("&lt;UI&gt;", '<input id="in_q"', '<select id="sel_mode"', "<option>dark</option>", "<li>B</li>", "<th>Col1</th>", "<td>y</td>", '<img class="sutra-img"', ".card{max-width:500px}"):
    assert needle in out, needle
PY

# 3. Stdlib hints cover v9/v10 modules
python3 - "$SUTRA" << 'PY' && pass "v10.0 stdlib hints suggest crypto.sutra and crypto_tls.sutra" || fail "v10.0 stdlib hints suggest crypto.sutra and crypto_tls.sutra"
import subprocess, sys
r1 = subprocess.run([sys.argv[1], "--check"], input='allow screen\nset h to sha256_hex of "a"\n', text=True, capture_output=True)
assert "stdlib/crypto.sutra" in r1.stderr, r1.stderr
r2 = subprocess.run([sys.argv[1], "--check"], input="allow screen\ndo hkdf_extract\n", text=True, capture_output=True)
assert "stdlib/crypto_tls.sutra" in r2.stderr, r2.stderr
PY

# 4. sutractl fmt & new
python3 - "$ROOT" << 'PY' && pass "v10.0 sutractl fmt & new scaffold work cleanly" || fail "v10.0 sutractl fmt & new scaffold work cleanly"
import os, shutil, subprocess, sys, tempfile
root = sys.argv[1]
ctl = os.path.join(root, "sutractl")
td = tempfile.mkdtemp(prefix="sutra_t10_")
pname = os.path.basename(td) + "_p"
try:
    bad = os.path.join(td, "a.sutra")
    open(bad, "w").write('allow screen   \nwhen 1 is 1:\n\tsay "ok"\n\n\n\n')
    assert subprocess.run([ctl, "fmt", "--check", bad], stdout=subprocess.DEVNULL).returncode == 1
    subprocess.check_call([ctl, "fmt", bad], stdout=subprocess.DEVNULL)
    assert subprocess.run([ctl, "fmt", "--check", bad]).returncode == 0
    assert open(bad).read() == 'allow screen\nwhen 1 is 1:\n    say "ok"\n'
    subprocess.check_call([ctl, "new", pname], cwd=root, stdout=subprocess.DEVNULL)
    out = subprocess.check_output([ctl, "run", f"{pname}/test_{pname}.sutra"], cwd=root, text=True)
    assert "[PASS] basic math" in out and "0 failed" in out, out
finally:
    shutil.rmtree(td, ignore_errors=True)
    shutil.rmtree(os.path.join(root, pname), ignore_errors=True)
PY

# 5. Pure-Sutra TLS 1.3 RFC test vectors (HKDF-SHA256, Poly1305, ChaCha20-Poly1305 AEAD, X25519)
V10_TLS_OUT="$("$ROOT/sutractl" run "$ROOT/apps/19_tls_crypto_lab.sutra")"
[[ "$V10_TLS_OUT" == *"HKDF_PRK: PASS"* && "$V10_TLS_OUT" == *"HKDF_OKM: PASS"* && "$V10_TLS_OUT" == *"POLY1305: PASS"* && "$V10_TLS_OUT" == *"AEAD_TAG: PASS"* && "$V10_TLS_OUT" == *"AEAD_OPEN: PASS"* && "$V10_TLS_OUT" == *"AEAD_TAMPER_REJECT: PASS"* && "$V10_TLS_OUT" == *"X25519_ALICE_PUB: PASS"* && "$V10_TLS_OUT" == *"X25519_SHARED_SECRET: PASS"* && "$V10_TLS_OUT" == *"E2E_ECDHE_HKDF_AEAD: PASS"* ]] && pass "v10.0 apps/19_tls_crypto_lab.sutra passes all RFC 5869/8439/7748 vectors" || { echo "  got: [$V10_TLS_OUT]"; fail "v10.0 apps/19_tls_crypto_lab.sutra passes all RFC 5869/8439/7748 vectors"; }

# 6. Unified official S+line logo across SVG, Studio, Site, Playground, and Social Preview
python3 - "$ROOT" << 'PY' && pass "v10.0 unified S+line logo & decluttered UI markers present" || fail "v10.0 unified S+line logo & decluttered UI markers present"
import os, struct, sys
root = sys.argv[1]
for rel in ("assets/sutra_logo.svg", "site/sutra_logo.svg", "studio/ui/index.html", "site/studio.html", "site/index.html", "site/playground.html"):
    txt = open(os.path.join(root, rel), "r", encoding="utf-8").read()
    assert 'viewBox="0 0 32 32"' in txt and 'x1="3.5" y1="16" x2="28.5" y2="16"' in txt, rel
for rel in ("studio/ui/index.html", "site/studio.html"):
    txt = open(os.path.join(root, rel), "r", encoding="utf-8").read()
    assert 'id="studioMoreMenu"' in txt and 'popover="auto"' in txt and 'id="sbConnLabel"' in txt and 'v8.0' not in txt, rel
pg = open(os.path.join(root, "site", "playground.html"), "r", encoding="utf-8").read()
assert 'id="lineGutter"' in pg, "missing playground gutter"
og = open(os.path.join(root, "assets", "sutra_social_preview.png"), "rb").read(24)
assert og[:8] == b"\x89PNG\r\n\x1a\n" and struct.unpack(">II", og[16:24]) == (1280, 640)
PY

echo ""
echo "======================================"
echo "TOTAL: $PASS passed, $FAIL failed"
echo "======================================"
[ "$FAIL" -eq 0 ]
