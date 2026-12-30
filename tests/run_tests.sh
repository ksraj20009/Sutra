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
mov_x0_1, adr_x1, mov_x2, mov_x8_64, svc0 = struct.unpack_from("<5I", b, 0x78)
assert mov_x0_1 == 0xd2800020 and mov_x8_64 == 0xd2800808 and svc0 == 0xd4000001
assert (adr_x1 & 0x9f00001f) == 0x10000001
off = (((adr_x1 >> 5) & 0x7ffff) << 2) | ((adr_x1 >> 29) & 3)
assert b[0x7c + off : 0x7c + off + 12] == b"Namaste from"
' && pass "v5 target arm64 ELF64 header & AArch64 opcodes" || fail "v5 target arm64"

echo ""
echo "=== 19. All 12 Showcase Apps Verification ==="
(cd "$TMP" && "$SUTRA" < "$ROOT/apps/01_todo_db.sutra" > a01 && chmod +x a01 && ./a01 | grep -q "3 Ship 12 showcase apps 0") && pass "app 01_todo_db.sutra" || fail "app 01_todo_db.sutra"
("$SUTRA" < "$ROOT/apps/01_todo_sql.sutra" > "$TMP/a01.sql" && [ "$(sqlite3 :memory: < "$TMP/a01.sql")" = "3|Ship 12 showcase apps|0" ]) && pass "app 01_todo_sql.sutra (sqlite3)" || fail "app 01_todo_sql.sutra"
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
(cd "$TMP" && "$SUTRA" < "$ROOT/apps/05_quantum_lab.sutra" > a05 && chmod +x a05 && ./a05 | grep -q "Grover P(|11>)=1") && pass "app 05_quantum_lab.sutra" || fail "app 05_quantum_lab.sutra"
("$SUTRA" < "$ROOT/apps/05_quantum_grover_qasm.sutra" | grep -q "cz q\[0\], q\[1\];") && pass "app 05_quantum_grover_qasm.sutra" || fail "app 05_quantum_grover_qasm.sutra"
("$SUTRA" < "$ROOT/apps/06_cpu_alu_chip.sutra" | grep -q "module sutra_alu_counter") && pass "app 06_cpu_alu_chip.sutra" || fail "app 06_cpu_alu_chip.sutra"
PID_OUT="$(cd "$TMP" && "$SUTRA" < "$ROOT/apps/07_robotics_pid.sutra" > a07 && chmod +x a07 && ./a07)"
[[ "$PID_OUT" == *"cycle=24 pos=99."* ]] && pass "app 07_robotics_pid.sutra (converges to 100)" || { echo "$PID_OUT" | tail -n 5; fail "app 07_robotics_pid.sutra"; }
"$SUTRA" < "$ROOT/apps/08_wasm_fib.sutra" > "$TMP/a08.wasm"
W08="$(node -e 'const fs=require("fs");const b=fs.readFileSync(process.argv[1]);if(!WebAssembly.validate(b))process.exit(1);const i=new WebAssembly.Instance(new WebAssembly.Module(b));console.log(i.exports.fib(20n).toString(),i.exports.fact(10n).toString(),i.exports.quad_plus_one(10n).toString());' "$TMP/a08.wasm" 2>&1 || true)"
[ "$W08" = "6765 3628800 41" ] && pass "app 08_wasm_fib.sutra (fib/fact/quad in Node.js)" || { echo "  got: $W08"; fail "app 08_wasm_fib.sutra"; }
KV_OUT="$(cd "$ROOT/apps" && "$SUTRA" < 09_json_kv_cli.sutra > "$TMP/a09" && chmod +x "$TMP/a09" && "$TMP/a09")"
[[ "$KV_OUT" == *"Entries=2 ASHA=98 RAVI=87"* && "$KV_OUT" == *"SET ASHA=98; SET RAVI=87;"* ]] && pass "app 09_json_kv_cli.sutra" || { echo "  got: $KV_OUT"; fail "app 09_json_kv_cli.sutra"; }
("$SUTRA" < "$ROOT/apps/10_habit_tracker_ui.sutra" | grep -q "sutraAdd('focus',25)") && pass "app 10_habit_tracker_ui.sutra" || fail "app 10_habit_tracker_ui.sutra"
("$SUTRA" < "$ROOT/apps/11_gpu_kernels_cuda.sutra" | grep -q "__global__ void sutra_matmul") && pass "app 11_gpu_kernels_cuda.sutra" || fail "app 11_gpu_kernels_cuda.sutra"
("$SUTRA" < "$ROOT/apps/11_gpu_kernels_wgsl.sutra" | grep -q "fn sutra_sigmoid") && pass "app 11_gpu_kernels_wgsl.sutra" || fail "app 11_gpu_kernels_wgsl.sutra"
(file "$TMP/a12.arm64" | grep -q "ARM aarch64") && pass "app 12_arm64_hello.sutra" || fail "app 12_arm64_hello.sutra"

echo ""
echo "======================================"
echo "TOTAL: $PASS passed, $FAIL failed"
echo "======================================"
[ "$FAIL" -eq 0 ]
