# Sutra v10.0.0 Formal Grammar (EBNF)

This document is the formal Extended Backus–Naur Form (EBNF) specification for **Sutra v10.0.0** as implemented by the self-hosted compiler [`src/sutra.sutra`](../src/sutra.sutra) (`./sutra --version` → `Sutra v10.0.0`, static Linux x86-64 ELF64, `needs_library == 0`).

Notation:
- `::=` defines a non-terminal production.
- `"..."` denotes literal terminal text or keywords.
- `|` denotes alternation; `( ... )` groups alternatives.
- `[ ... ]` denotes zero or one occurrence (optional).
- `{ ... }` denotes zero or more occurrences.
- `NEWLINE`, `INDENT`, `DEDENT`, `EOF` are significant layout tokens produced by *Padaccheda* (lexer).

---

## 1. Lexical Structure & Tokens (*Padaccheda*)

Each token records `(kind, begin, span, value, line_no, col, after_point)`.

```ebnf
source_file     ::= { line } EOF ;
line            ::= [ comment ] NEWLINE
                  | INDENT statement_or_decl [ comment ] NEWLINE
                  | DEDENT ;

comment         ::= "#" { any_char_except_newline } ;

whitespace      ::= " " | "\t" | "\r" ;

ident           ::= letter { letter | digit | "_" } ;   (* must NOT be reserved *)
letter          ::= "A".."Z" | "a".."z" | "_" ;
digit           ::= "0".."9" ;

int_lit         ::= [ "-" ] digit { digit } ;           (* 64-bit signed integer *)
dec_lit         ::= [ "-" ] digit { digit } "." digit { digit } ;
                                                        (* <= 15 significant digits; no letters touching numbers *)

string_lit      ::= '"' { str_char | escape_seq } '"' ;
escape_seq      ::= '\"' | "\\" | "\n" ;                (* unknown escapes raise E001 *)
str_char        ::= any_char_except_quote_backslash_newline ;

(* Interpolation applies inside `say`/`show`/`print` string literals only. *)
(* Only simple variable identifiers `{var}` are interpolated; JSON objects such *)
(* as `{"ok":true}` and non-identifier braces like `{expr}` stay literal.       *)
interp_segment  ::= "{" ident "}" ;

punct           ::= ":" | "," | "(" | ")" | "." ;
```

### Indentation Rules (`E002`)
- Blocks start with `":"` at the end of a header line, followed by a `NEWLINE` and at least one indented body line (4 spaces recommended; tabs/inconsistent indents that do not align with enclosing block depth emit `E002`).
- Top-level statements and declarations must begin at column 1 (`indent == 0`); unexpected leading indentation raises `E002`.
- An empty body after `":"` raises `E002: expected indented lines after ':'`.
- Blank lines and `#` comment-only lines do not alter indentation depth.

### Reserved Words
The following words are reserved by `src/sutra.sutra` and cannot be used as variable/parameter identifiers:

```text
plus minus times divided by remainder is not less more than at most least
and or set to say if otherwise while give back allow increase decrease
write file screen with of shared list bytes text size item byte input read
into send complain stop do for from repeat each in leave thing add letter
clear save load serve on port reply starts ask number decimal decimals
whole round root growing run program status greater bigger smaller
subtract multiply divide print define keep make when
```

Contextual keywords parsed in specific positions include: `target`, `use`, `defs`, `deny`, `as`, `be`, `else`, `exit`, `loop`, `user`, `times`, `folder`, `env`, `os`, `db`, `net`, `ai`, `hw`, `quantum`, `ffi`, `args`, `count`, `arg`, `list`, `files`, `delete`, `rename`, `exists`, `current`, `change`, `http`, `method`, `path`, `body`, `html`, `json`, `plain`, `missing`, `parallel`, `fetch`, `table`, `insert`, `values`, `where`, `trait`, `needs`, `follows`, `try`, `fails`, `heap`, `map`, `entry`, `has`, `dot`, `cosine`, `relu`, `sigmoid`, `matmul`, `nearest`, `chip`, `register`, `wire`, `clock`, `realtime`, `every`, `ms`, `cycles`, `qubits`, `h`, `x`, `y`, `z`, `s`, `t`, `cnot`, `cz`, `swap`, `measure`, `qprob`, `qprob1`, `qmeas`, `ui`, `page`, `heading`, `state`, `button`, `adds`, `map_exec`, `call_addr`.

---

## 2. Program Structure & Top-Level Directives

```ebnf
program         ::= { top_item } EOF ;

top_item        ::= target_decl
                  | import_decl
                  | cap_decl
                  | define_decl
                  | keep_decl
                  | shared_decl
                  | trait_decl
                  | thing_decl
                  | action_decl
                  | chip_decl
                  | quantum_decl
                  | ui_decl
                  | statement ;

target_decl     ::= "target" target_name ;
target_name     ::= "elf"       (* out_target = 0, default: Linux x86-64 ELF64 *)
                  | "ir"        (* out_target = 1: K-IR frame dump *)
                  | "verilog"   (* out_target = 2: experimental, emitted only *)
                  | "qasm"      (* out_target = 3: OpenQASM 3.0 *)
                  | "html"      (* out_target = 4: single-file reactive HTML/CSS/JS *)
                  | "sql"       (* out_target = 5: SQL DDL/DML *)
                  | "wasm"      (* out_target = 6: binary WebAssembly .wasm *)
                  | "arm64"     (* out_target = 7: experimental, emitted only *)
                  | "cuda"      (* out_target = 8: experimental, emitted only *)
                  | "wgsl"      (* out_target = 9: experimental, emitted only *)
                  | "check" ;   (* out_target = 10: multi-error JSON diagnostics *)

import_decl     ::= "use" [ "defs" ] string_lit ;
                  (* Loads file via Linux sys_openat/sys_read with cycle guard. *)
                  (* `use defs "<file>.defs.sutra"` imports companion definitions. *)
```

### Constants & Read-Only Bindings (`define` / `keep`)
```ebnf
define_decl     ::= "define" ident "as" literal ;
literal         ::= int_lit | dec_lit | string_lit ;
                  (* Top-level lexical constant (column 0 only; else E003). *)
                  (* Usable in expressions, buffer sizes, ports, repeat counts, paths. *)

keep_decl       ::= "keep" ( ident | string_lit ) "as" expr ;
                  (* Read-only binding. Top-level literal form is visible inside `to` *)
                  (* actions. Reassignment or redefinition fails with E005. *)
```

---

## 3. Capabilities & Policy Overrides (*Utsarga–Apavāda*)

```ebnf
cap_decl        ::= ( "allow" | "deny" ) cap_spec ;

cap_spec        ::= "screen"
                  | "input"
                  | "file" string_lit
                  | "folder" string_lit
                  | "env"
                  | "os"
                  | "program" string_lit
                  | "port" int_expr
                  | "db" string_lit
                  | "net"
                  | "ai"
                  | "hw"
                  | "quantum"
                  | "ffi" string_lit ;
```

### Capability / Deny Precedence Matrix

| Capability | Enables | Specific `deny` Override | Notes |
| --- | --- | --- | --- |
| `allow screen` | `say` / `show` / `print` | — | Output to stdout |
| `allow input` | `ask` / `ask user` / `read` | — | Stdin input |
| `allow file "<p>"` | Read/write/delete/rename literal file `<p>` | `deny file "<p>"` | Literal path must match (or lie under allowed folder/`allow os`) |
| `allow folder "<d>"` | Literal folder ops inside `<d>` (`..` escapes rejected) | `deny folder "<d>"` | `deny folder` always overrides `allow folder` and `allow os` |
| `allow env` | `env <key> into <text>` | `deny env` | Also satisfied by `allow os` unless `deny env` or `deny os` is set |
| `allow os` | Dynamic-path file/folder syscalls, `cwd`, `chdir`, `env` | `deny os`, `deny file`, `deny folder`, `deny env` | Required for non-literal path expressions |
| `allow program "<p>"` | `run program "<p>" ...` | `deny program "<p>"` | Subprocess execution |
| `allow port <n>` | `serve` / `serve parallel` on port `<n>` | `deny port <n>` | HTTP server bind/listen |
| `allow db "<f>"` | `save table` / `load table` / `.sdb` DB ops on `<f>` | `deny db "<f>"` | Binary `SDB1` persistence |
| `allow net` | `fetch` native TCP/HTTP client | — | Plain TCP/HTTP (TLS deferred) |
| `allow ai` | `dot`, `cosine`, `relu`, `sigmoid`, `matmul`, `nearest` | — | Native SSE2 tensor ops |
| `allow hw` | `chip`, `realtime every ... ms for ... cycles:` | — | RTL emission & monotonic loop |
| `allow quantum` | `quantum <1..8> qubits:`, gates, `qprob`, `qprob1`, `qmeas` | — | Native SSE2 sim + OpenQASM 3.0 |
| `allow ffi "<lib>"` | `ffi`, `map_exec`, `call_addr` | — | Forbidden inside `realtime` loops |

Rule (*Utsarga–Apavāda*): **any matching `deny` overrides any `allow`**, including `allow os`. Missing capability or `deny` match fails statically with `E007` (`BLOCKED:`).

---

## 4. Declarations

```ebnf
shared_decl     ::= "shared" [ "decimal" ] ident
                  | "shared" "text" ident "size" size_expr
                  | "shared" "bytes" ident "size" size_expr
                  | "shared" "list" [ "decimal" ] ident "size" size_expr
                  | "shared" "heap" ident "size" size_expr
                  | "shared" "map" ident
                  | "shared" "table" ident "with" table_col { "," table_col } ;

table_col       ::= [ "text" | "decimal" ] ident ;
size_expr       ::= int_lit | define_name ;

trait_decl      ::= "trait" ident ":" NEWLINE INDENT { "needs" ident NEWLINE } DEDENT ;

thing_decl      ::= "thing" ident [ "from" ident ] [ "follows" ident ] ":"
                    NEWLINE INDENT { field_decl | action_decl } DEDENT ;
field_decl      ::= [ "decimal" ] ident
                  | "text" ident "size" size_expr ;

action_decl     ::= "to" [ "text" | "decimal" ] ident [ "with" param_list ] ":" block ;
param_list      ::= param { "," param } ;
param           ::= [ "text" | "decimal" ] ident ;

block           ::= NEWLINE INDENT statement { statement } DEDENT ;
```

---

## 5. Statements & Conversational Aliases

```ebnf
statement       ::= bind_stmt
                  | keep_stmt
                  | arith_mut_stmt
                  | io_stmt
                  | branch_stmt
                  | loop_stmt
                  | control_stmt
                  | try_stmt
                  | call_stmt
                  | collection_stmt
                  | db_stmt
                  | ai_stmt
                  | os_stmt
                  | http_stmt
                  | ffi_stmt
                  | rt_stmt ;

(* Bindings & Aliases *)
bind_stmt       ::= ( "set" | "create" ) ident "to" expr
                  | "set" "item" expr "of" ident "to" expr
                  | "set" "byte" expr "of" ident "to" expr
                  | "set" "entry" text_expr "of" ident "to" expr
                  | "make" ident "be" expr ;              (* conversational alias for `set ... to ...` *)

arith_mut_stmt  ::= "increase" ident "by" expr
                  | "decrease" ident "by" expr ;

(* Console I/O *)
io_stmt         ::= ( "say" | "show" | "print" ) expr
                  | "ask" [ "user" ] [ "number" | "decimal" ] [ string_lit ] "into" ident
                  | "read" "file" path_expr "into" shared_text ;

(* Conditionals (`when` = `if`, `else` = `otherwise`) *)
branch_stmt     ::= ( "if" | "when" ) cond ":" block
                    { ( "otherwise" | "else" ) ( "if" | "when" ) cond ":" block }
                    [ ( "otherwise" | "else" ) ":" block ] ;

(* Loops *)
loop_stmt       ::= "while" cond ":" block
                  | "repeat" atom "times" ":" block       (* bounded loop, hidden counter *)
                  | "for" ident "from" expr "to" expr ":" block
                  | "for" "each" ident "in" list_ident ":" block ;

(* Control Flow (`exit loop` = `leave`) *)
control_stmt    ::= "give" "back" expr
                  | "leave" | "exit" "loop"
                  | "stop"
                  | "complain" expr ;

(* Error Recovery *)
try_stmt        ::= "try" ":" block "if" "it" "fails" ":" block ;

(* Action / Method Calls *)
call_stmt       ::= "do" ident [ "of" arg_list ]
                  | "do" ident "on" ident [ "with" arg_list ] ;
arg_list        ::= expr { "," expr } ;

(* Buffers, Lists, Heaps, Maps *)
collection_stmt ::= "add" [ "letter" ] expr "to" ( shared_text | ident )
                  | "clear" ident ;

(* Persistent DB & SQL *)
db_stmt         ::= "insert" "into" ident "values" arg_list
                  | "delete" "from" ident "where" ident "is" expr
                  | "select" "from" ident [ "where" ident "is" expr ]
                  | "save" "table" ident "to" "file" string_lit
                  | "load" "table" ident "from" "file" string_lit ;

(* AI / Tensor (requires `allow ai`) *)
ai_stmt         ::= "matmul" ident "," ident "into" ident "size" expr "," expr "," expr ;

(* Subprocess & FFI *)
ffi_stmt        ::= "run" "program" string_lit [ "with" arg_list ] [ "into" shared_text ]
                  | "call_addr" expr [ "with" arg_list ] ;

(* Real-Time Robotics (requires `allow hw`; forbids non-deterministic ops) *)
rt_stmt         ::= "realtime" "every" int_expr "ms" "for" int_expr "cycles" ":" block ;
```

---

## 6. Domain Blocks (`chip`, `quantum`, `ui page`)

```ebnf
chip_decl       ::= "chip" ident ":" NEWLINE INDENT
                    { ( "input" | "output" | "register" | "wire" ) ident [ "bits" int_lit ] NEWLINE
                    | "on" "clock" ":" block }
                    DEDENT ;

quantum_decl    ::= "quantum" int_lit "qubits" ":" NEWLINE INDENT
                    { q_stmt NEWLINE } DEDENT ;
q_stmt          ::= ( "h" | "x" | "y" | "z" | "s" | "t" ) int_expr
                  | ( "cnot" | "cz" | "swap" ) int_expr "," int_expr
                  | "measure" int_expr ;

ui_decl         ::= "ui" "page" string_lit ":" NEWLINE INDENT
                    { "ui" "heading" string_lit NEWLINE
                    | "ui" "text" string_lit NEWLINE
                    | "ui" "state" ident "to" int_lit NEWLINE
                    | "ui" "button" string_lit "adds" int_lit "to" ident NEWLINE }
                    DEDENT ;
```

---

## 7. Zero-Libc OS Syscalls, CLI Args & Env

All OS syscalls execute directly via Linux x86-64 `syscall` (`0f 05`) with zero libc. Process prologue stores `argc` at `0x10011850`, `argv` at `0x10011858`, and `envp` at `0x10000000`.

```ebnf
os_stmt         ::= "arg" atom "into" shared_text
                  | "env" atom "into" shared_text
                  | "list" "files" "in" atom "into" shared_text
                  | "make" "folder" atom
                  | "delete" "file" atom
                  | "rename" "file" atom "to" atom
                  | "current" "folder" "into" shared_text
                  | "change" "folder" atom
                  | "write" expr "to" "file" ( string_lit | atom ) ;
```

| Syntax | Syscall (`rax`) | Capability | `status` / Result |
| --- | --- | --- | --- |
| `args count` | Prologue (`0x10011850`) | none | Expression → integer `argc` |
| `arg <i> into <dst>` | Prologue (`0x10011858`) | none | Copies `argv[i]` into `shared text` (empty if OOB) |
| `env <key> into <dst>` | Prologue (`0x10000000`) | `allow env` / `allow os` (not `deny env`) | Copies value into `shared text` |
| `list files in <dir> into <dst>` | `sys_getdents64` (`217`) | `allow folder` / `allow os` (dynamic: `allow os`) | Newline-separated names (no `.`/`..`); `status` = count or `-1` |
| `make folder <dir>` | `sys_mkdirat` (`258`, `0755`) | `allow folder` / `allow os` (dynamic: `allow os`) | `status` = syscall return (`0` OK) |
| `delete file <path>` | `sys_unlinkat` (`263`, retries `AT_REMOVEDIR` on `-EISDIR`) | `allow file` / `allow os` (dynamic: `allow os`) | `status` = syscall return (`0` OK) |
| `rename file <old> to <new>` | `sys_renameat` (`264`) | `allow file` / `allow os` (dynamic: `allow os`) | `status` = syscall return (`0` OK) |
| `file exists <path>` | `sys_faccessat` (`269`) | `allow file` / `allow os` (dynamic: `allow os`) | Expression → `1` or `0` |
| `current folder into <dst>` | `sys_getcwd` (`79`) | `allow os` / `allow folder` | Stores cwd in `shared text` |
| `change folder <dir>` | `sys_chdir` (`80`) | `allow folder` / `allow os` (dynamic: `allow os`) | `status` = syscall return (`0` OK) |
| `write <text> to file <path>` | `sys_openat`/`sys_write` | `allow file` / `allow os` (dynamic: `allow os`) | Creates/truncates file; `status` = result |

---

## 8. HTTP Server & TCP Client Helpers

Inside `serve` / `serve parallel`, `rt_http_read` (label `77`) loops `sys_read` until `\r\n\r\n` or `\n\n` plus the full `Content-Length` body (handles fragmented TCP reads).

```ebnf
http_stmt       ::= "serve" [ "parallel" ] "on" "port" int_expr "into" shared_text ":" block
                  | "http" ( "method" | "path" | "body" ) "from" atom "into" shared_text
                  | "reply" "status" atom "text" atom "with" expr
                  | "reply" "file" atom [ "text" atom ]
                  | "reply" [ "html" | "json" | "plain" | "missing" ] expr
                  | "fetch" string_lit "port" int_expr "path" string_lit "into" shared_text ;
```

- `reply status <code> text <ctype> with <body>` emits `HTTP/1.0 <code> <reason>`, `Content-Type`, `Content-Length`, and `Connection: close`.
- `reply file <path> [text <ctype>]` auto-detects MIME for `.html`, `.json`, `.js`, `.css`, `.svg`, `.txt`, `.sutra` (fallback `application/octet-stream`), returning `404 Not Found` if missing.
- `reply html` is an alias for `reply` (`text/html`); `reply json` uses `application/json`; `reply plain` uses `text/plain`; `reply missing` emits `404 Not Found`.

---

## 9. Expressions & Strict Precedence Bracketing (`E006`)

Sutra **refuses ambiguous unbracketed expressions** instead of silently guessing precedence:
- Mixing additive (`plus`/`minus`/`subtract`) with multiplicative (`times`/`divided by`/`multiply`/`divide`/`remainder`) without parentheses raises `E006`.
- Mixing `and` with `or` without parentheses raises `E006`.
- Chaining comparisons (`a is b is c` or `a is less than b is less than c`) without parentheses raises `E006`.
- Nesting unparenthesized `of` action calls raises `E006`.

```ebnf
expr            ::= cond ;

cond            ::= bool_term { bool_op bool_term } ;
bool_op         ::= "and" | "or" ;                      (* mixing `and` & `or` without parens -> E006 *)

bool_term       ::= arith [ cmp_op arith ] ;
cmp_op          ::= "is" [ "not" ]
                  | "is" ( "less" | "more" | "greater" | "bigger" | "smaller" ) "than"
                  | "is" "at" ( "most" | "least" )
                  | "starts" "with" ;

arith           ::= atom { arith_op atom } ;
arith_op        ::= "plus" | "minus" | "subtract"
                  | "times" | "multiply"
                  | "divided" "by" | "divide"
                  | "remainder" ;                       (* mixing +,- with *,/,% without parens -> E006 *)

atom            ::= int_lit | dec_lit | string_lit | ident | "status"
                  | "(" expr ")"
                  | "args" "count"
                  | "file" "exists" atom
                  | "size" "of" atom
                  | "item" atom "of" ident
                  | "byte" atom "of" atom
                  | "entry" atom "of" ident
                  | "has" "entry" atom "in" ident
                  | "dot" "of" ident "," ident
                  | "cosine" "of" ident "," ident
                  | "relu" "of" atom
                  | "sigmoid" "of" atom
                  | "nearest" ident "in" ident "count" atom "dims" atom
                  | "qprob" "of" atom
                  | "qprob1" "of" atom
                  | "qmeas" "of" atom
                  | "ffi" string_lit [ "with" arg_list ]
                  | "map_exec" "of" atom
                  | "round" "of" atom | "whole" "of" atom | "root" "of" atom
                  | ident [ "of" arg_list ] ;
```

---

## 10. Kāraka-IR (`kir_*`) Mapping

Every Sutra statement and declaration lowers into a 7-slot Kāraka Frame (`kir_dhatu`, `kir_kartr`, `kir_karman`, `kir_karana`, `kir_samp`, `kir_apad`, `kir_adhi`, plus `kir_line`).

- **Dhātu opcodes (`1..36`)**:
  `1 CAP_ALLOW`, `2 CAP_DENY`, `3 DECL_SHARED`, `4 DECL_THING`, `5 DECL_ACTION`, `6 BIND`, `7 UPDATE`, `8 IO_OUT`, `9 IO_IN`, `10 FILE_OP`, `11 PROC_EXEC`, `12 HTTP_SERVE`, `13 HTTP_REPLY`, `14 BRANCH`, `15 LOOP`, `16 CALL`, `17 RETURN`, `18 STOP`, `19 DB_TABLE`, `20 DB_INSERT`, `21 DB_SELECT`, `22 AI_OP`, `23 UI_NODE`, `24 FFI_CALL`, `25 HW_MODULE`, `26 HW_RULE`, `27 RT_LOOP`, `28 Q_BLOCK`, `29 Q_GATE`, `30 Q_MEASURE`, `31 TRY_BLOCK`, `32 TRAIT_DECL`, `33 MAP_OP`, `34 HEAP_OP`, `35 TARGET_SEL`, `36 USE_IMPORT`.
- **Karaṇa capabilities (`0..15`)**:
  `0 none`, `1 cap:screen`, `2 cap:input`, `3 cap:file`, `4 cap:program`, `5 cap:port`, `6 cap:db`, `7 cap:net`, `8 cap:ai`, `9 cap:hw`, `10 cap:quantum`, `11 cap:ffi`, `12 cap:heap`, `13 cap:env`, `14 cap:os`, `15 cap:folder`.

See [`karaka_ir.md`](./karaka_ir.md) for the full schema.

---

## 11. Diagnostic Error Codes (`E001`–`E009`)

In check mode (`./sutra --check`, `./sutra --check-json`, or `target check`), up to **64** diagnostics are collected without stopping at the first error.

| Code | Category | Typical Trigger |
| --- | --- | --- |
| `E001` | Lexical | Unknown escape, unclosed quote, invalid/oversized number, bad punctuation, letters touching digits (suppresses cascading `E003` on the same line) |
| `E002` | Indentation | Missing indented block after `:`, unexpected indent, top-level statement not at column 1 |
| `E003` | Syntax | Unexpected/unknown word (includes edit-distance keyword hint), `define` outside column 0, malformed statement |
| `E004` | Resolution | Undefined variable, field, or action (includes Levenshtein nearest-name hint) |
| `E005` | Type / Immutability | Type mismatch, duplicate definition, reassigning/redefining a read-only `define` or `keep` binding |
| `E006` | Precedence / Ambiguity | Unbracketed mixed `plus`/`times`, mixed `and`/`or`, chained comparison, unclear nesting |
| `E007` | Capability / Security | Missing `allow ...`, `deny ...` override (`BLOCKED:`), dynamic path without `allow os`, non-deterministic op in `realtime` |
| `E008` | Control Flow | `give back` outside `to`, `leave` outside loop, unreachable code warning/error |
| `E009` | File / Import | Unreadable input source file or missing `use` / `use defs` target |

JSON schema emitted by `./sutra --check-json` (`stdout`, exit `0`):
```json
{
  "ok": false,
  "errors": [
    {
      "line": 12,
      "col": 5,
      "severity": "error",
      "code": "E006",
      "message": "mixing 'plus' and 'times' is unclear",
      "hint": "Add parentheses '(' ... ')' to make the order explicit."
    }
  ]
}
```
Human mode (`./sutra --check [<file>]`) prints `line N:C [E00X] message (hint: ...)` to `stderr` and exits `0` when clean or `1` when errors exist.
