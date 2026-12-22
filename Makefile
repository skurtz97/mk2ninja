.POSIX:
.SUFFIXES:

CC = cc
ZCC = ibm-clang
CSTD = -std=c23
WARN = -Wall -Wextra -Wshadow -Wstrict-prototypes -Wmissing-prototypes -Wconversion -Wpedantic -Werror
CPPFLAGS = -D_XOPEN_SOURCE=700
ZCPPFLAGS = -D_XOPEN_SOURCE=600 -D_POSIX_C_SOURCE=200809L -D_ALL_SOURCE
CFLAGS = $(CSTD) -O2 $(WARN)
LDFLAGS =
CLANG_FORMAT = clang-format
CLANG_TIDY = clang-tidy
PREFIX = /usr/local
BINDIR = $(PREFIX)/bin

.PHONY: all check format format-check tidy ninja install clean

all: mk2ninja

mk2ninja: mk2ninja.c
	@if uname -s | grep -q OS/390; then \
	    $(ZCC) $(ZCPPFLAGS) $(CSTD) -O2 -m64 $(WARN) \
	        -fzos-le-char-mode=ascii -o $@ mk2ninja.c $(LDFLAGS); \
	else \
	    $(CC) $(CPPFLAGS) $(CFLAGS) -o $@ mk2ninja.c $(LDFLAGS); \
	fi

ninja: mk2ninja
	./mk2ninja

check: mk2ninja
	sh tests/run.sh ./mk2ninja

format:
	$(CLANG_FORMAT) -i mk2ninja.c

format-check:
	$(CLANG_FORMAT) --dry-run --Werror mk2ninja.c

tidy:
	$(CLANG_TIDY) mk2ninja.c -- $(CPPFLAGS) $(CSTD) $(WARN)

install: mk2ninja
	mkdir -p $(BINDIR)
	cp mk2ninja $(BINDIR)/mk2ninja

clean:
	rm -f mk2ninja build.ninja build.ninja.new .ninja_log .ninja_deps
