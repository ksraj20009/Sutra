#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SUTRA="$ROOT/sutra"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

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
(cd "$TMP" && "$SUTRA" < "$ROOT/examples/v3/greet.sutra" > greet && chmod +x greet && printf 'Asha\n20\n' | ./greet | grep -q "Hello Asha, next year you will be 21") && pass "v3 greet.sutra" || fail "v3 greet.sutra"
(cd "$TMP" && "$SUTRA" < "$ROOT/examples/v3/ai.sutra" > ai && chmod +x ai && ./ai | tail -n 1 | grep -qx "21") && pass "v3 ai.sutra" || fail "v3 ai.sutra"
(cd "$TMP" && "$SUTRA" < "$ROOT/examples/v3/school.sutra" > school && chmod +x school && ./school | tail -n 1 | grep -qx "83" && grep -q "Asha 92" school.html) && pass "v3 school.sutra" || fail "v3 school.sutra"
APPS_OUT="$(cd "$TMP" && "$SUTRA" < "$ROOT/examples/v3/apps.sutra" > apps && chmod +x apps && ./apps)" && [[ "$APPS_OUT" == *"Linux"* ]] && pass "v3 apps.sutra (uname/date)" || fail "v3 apps.sutra"

echo "=== 3. HTTP Server (website.sutra + reply json/plain) ==="
"$SUTRA" < "$ROOT/examples/v3/website.sutra" > "$TMP/web" && chmod +x "$TMP/web"
"$TMP/web" &
WPID=$!
sleep 0.3
BODY="$(python3 -c 'import urllib.request; print(urllib.request.urlopen("http://127.0.0.1:8080/about", timeout=2).read().decode())' 2>&1 || true)"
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
SQL_OUT="$(sqlite3 :memory: < "$TMP/out.sql" 2>&1 || true)"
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
WASM_OUT="$(node -e '
const fs = require("fs");
const b = fs.readFileSync(process.argv[1]);
if (!WebAssembly.validate(b)) { console.error("INVALID WASM"); process.exit(1); }
const m = new WebAssembly.Module(b);
const i = new WebAssembly.Instance(m);
console.log(i.exports.add_pair(17n, 25n).toString(), i.exports.formula(10n).toString());
' "$TMP/out.wasm" 2>&1 || true)"
[ "$WASM_OUT" = "42 31" ] && pass "target wasm validated & executed in Node.js" || { echo "  got: $WASM_OUT"; fail "target wasm"; }

echo "=== 11. C-ABI FFI (System V AMD64 raw compiled C function) ==="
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

(cd "$ROOT" && ./sutractl run examples/01_core_v4.sutra | grep -q "Recovered cleanly") && pass "example 01_core_v4.sutra" || fail "example 01_core_v4.sutra"
(cd "$ROOT" && ./sutractl run examples/02_oop_db_ai.sutra | grep -q "Asha 95") && pass "example 02_oop_db_ai.sutra" || fail "example 02_oop_db_ai.sutra"
(cd "$ROOT" && ./sutractl emit examples/03_web_ui.sutra "$TMP/e3.html" >/dev/null && grep -q "<h1>Sutra Counter</h1>" "$TMP/e3.html") && pass "example 03_web_ui.sutra" || fail "example 03_web_ui.sutra"
(cd "$ROOT" && ./sutractl emit examples/04_wasm_math.sutra "$TMP/e4.wasm" >/dev/null && node -e 'const fs=require("fs");const b=fs.readFileSync(process.argv[1]);if(!WebAssembly.validate(b))process.exit(1);' "$TMP/e4.wasm") && pass "example 04_wasm_math.sutra" || fail "example 04_wasm_math.sutra"
(cd "$ROOT" && ./sutractl emit examples/05_chip_counter.sutra "$TMP/e5.v" >/dev/null && grep -q "module counter" "$TMP/e5.v") && pass "example 05_chip_counter.sutra" || fail "example 05_chip_counter.sutra"
(cd "$ROOT" && ./sutractl run examples/06_quantum_bell.sutra | grep -q "0.5") && pass "example 06_quantum_bell.sutra" || fail "example 06_quantum_bell.sutra"
(cd "$ROOT" && ./sutractl emit examples/08_karaka_ir.sutra "$TMP/e8.kir" >/dev/null && grep -q "DHATU=Q_GATE" "$TMP/e8.kir") && pass "example 08_karaka_ir.sutra" || fail "example 08_karaka_ir.sutra"

echo ""
echo "======================================"
echo "TOTAL: $PASS passed, $FAIL failed"
echo "======================================"
[ "$FAIL" -eq 0 ]
