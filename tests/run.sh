#!/bin/sh
set -eu

MK2NINJA=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
WORKDIR=$(mktemp -d "${HOME}/tmp/mk2ninja-test.XXXXXX" 2>/dev/null || mktemp -d)
trap 'rm -rf "$WORKDIR"' EXIT

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

# 1. Self-conversion: mk2ninja converts its own Makefile.
cp Makefile mk2ninja.c "$WORKDIR/"
(cd "$WORKDIR" && "$MK2NINJA") || fail "self-conversion failed"
grep -q '^default all$' "$WORKDIR/build.ninja" || fail "missing default all"
grep -q '^build mk2ninja: file mk2ninja.c$' "$WORKDIR/build.ninja" || fail "missing mk2ninja rule"
grep -q "^build build.ninja: convert Makefile $MK2NINJA\$" "$WORKDIR/build.ninja" || fail "missing tracked self dependency"

# 2. PATH invocation must not add a bare binary name as a Ninja prerequisite.
PATHDIR="$WORKDIR/bin"
mkdir -p "$PATHDIR"
cp "$MK2NINJA" "$PATHDIR/mk2ninja"
(cd "$WORKDIR" && PATH="$PATHDIR:$PATH" mk2ninja) || fail "PATH invocation failed"
grep -q '^build build.ninja: convert Makefile$' "$WORKDIR/build.ninja" || fail "unexpected prerequisite on PATH invocation"
grep -q '^  command = mk2ninja$' "$WORKDIR/build.ninja" || fail "unexpected convert command on PATH invocation"

# 3. Macro overrides, .c.o inference, .PHONY tasks, and $(MAKE) handover.
TDIR="$WORKDIR/proj"
mkdir -p "$TDIR"
cat > "$TDIR/hello.c" <<'EOF'
#include <stdio.h>
int main(void) { puts("hello"); return 0; }
EOF
cat > "$TDIR/Makefile" <<'EOF'
.POSIX:
.SUFFIXES: .c .o

CC = cc
CFLAGS = -O2

.PHONY: all run clean build-posix build-zos

all: hello

hello:
	if uname -s | grep -q OS/390; then $(MAKE) build-zos; else $(MAKE) build-posix; fi

build-posix: hello.o
	$(CC) -o hello hello.o

build-zos: hello.o
	ibm-clang -o hello hello.o

.c.o:
	$(CC) $(CFLAGS) -c -o $@ $<

hello.o:

run: hello
	./hello

clean:
	rm -f hello hello.o
EOF

(cd "$TDIR" && "$MK2NINJA" CFLAGS=-O0) || fail "proj conversion failed"
grep -q 'cc -O0 -c -o hello.o hello.c' "$TDIR/build.ninja" || fail "macro override or .c.o inference failed"
grep -q '^build build-posix: phony hello$' "$TDIR/build.ninja" || fail "hand_over alias missing"
grep -q '^build build/tasks/run: task hello$' "$TDIR/build.ninja" || fail "phony task rule missing"

if command -v ninja >/dev/null 2>&1; then
    (cd "$TDIR" && ninja) || fail "ninja build failed"
    OUT=$(cd "$TDIR" && ninja run) || fail "ninja run failed"
    printf '%s\n' "$OUT" | grep -q 'hello' || fail "unexpected output from ninja run"
fi

# 4. Invalid arguments exit with 2.
set +e
(cd "$TDIR" && "$MK2NINJA" --bad-flag 2>/dev/null)
RC=$?
set -e
[ "$RC" -eq 2 ] || fail "expected exit 2 for bad argument, got $RC"

# 5. GNU/BSD macro operators (:=, ::=, ?=, +=) and ${VAR} expansion.
MDIR="$WORKDIR/macros"
mkdir -p "$MDIR"
cat > "$MDIR/Makefile" <<'EOF'
A = first
B := $(A)
A = second
C ::= ${B}-done
D ?= default-d
D ?= ignored-d
E = -Wall
E += -Wextra
B += extra

.PHONY: show
show:
	@echo "$(A) $(B) ${C} $(D) $(E)"
EOF
(cd "$MDIR" && "$MK2NINJA") || fail "macro operators conversion failed"
grep -q 'echo "second first extra first-done default-d -Wall -Wextra"' "$MDIR/build.ninja" || fail "macro operators expansion mismatch"

# 6. GNU/BSD conditionals and include directives.
CDIR="$WORKDIR/cond"
mkdir -p "$CDIR"
cat > "$CDIR/extra.mk" <<'EOF'
FROM_INC = yes
EOF
cat > "$CDIR/bsd.mk" <<'EOF'
BSD_INC = ok
EOF
cat > "$CDIR/Makefile" <<'EOF'
MODE = debug
include extra.mk
-include nonexistent.mk
.include "bsd.mk"
.-include "also-missing.mk"

ifeq ($(MODE),release)
  OPT = -O3
else ifeq ($(MODE),debug)
  OPT = -g
else
  OPT = -O0
endif

ifdef FROM_INC
  INC_FLAG = -DINC
endif

.if defined(BSD_INC) && ${MODE} != "release"
  BSD_FLAG = -DBSD
.elif ${MODE} == "release"
  BSD_FLAG = -DREL
.else
  BSD_FLAG = -DOTHER
.endif

.PHONY: show
show:
	@echo "$(OPT) $(INC_FLAG) $(BSD_FLAG)"
EOF
(cd "$CDIR" && "$MK2NINJA") || fail "conditionals/include conversion failed"
grep -q 'echo "-g -DINC -DBSD"' "$CDIR/build.ninja" || fail "conditionals evaluation mismatch"
grep -q '^build build.ninja: convert Makefile extra.mk bsd.mk ' "$CDIR/build.ninja" || fail "included files not tracked in build.ninja"

# 7. Unsupported Makefile construct exits with 1.
BDIR="$WORKDIR/bad"
mkdir -p "$BDIR"
printf 'not a valid line\n' > "$BDIR/Makefile"
set +e
(cd "$BDIR" && "$MK2NINJA" 2>/dev/null)
RC=$?
set -e
[ "$RC" -eq 1 ] || fail "expected exit 1 for invalid line, got $RC"

printf 'PASS: all mk2ninja tests passed\n'
