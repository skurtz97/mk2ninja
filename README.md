# mk2ninja

A small, standalone C23 program that converts a strictly POSIX `Makefile` into a `build.ninja` file.

The `Makefile` stays the single source of truth for the build: `build.ninja` is generated, not committed, and Ninja automatically regenerates it when `Makefile` (or a local `mk2ninja` binary) changes.

## Build

Requires a C23 compiler (no external dependencies):

```sh
make
```

Or compile directly without `make`:

```sh
cc -D_XOPEN_SOURCE=700 -std=c23 -O2 -o mk2ninja mk2ninja.c
```

Install into `/usr/local/bin` (or set `PREFIX=...`):

```sh
make install
```

## Usage

Run `mk2ninja` in a directory containing a `Makefile`:

```sh
mk2ninja [NAME=value ...]
ninja
ninja check
```

Passing `NAME=value` sets a macro just like on `make`'s command line (e.g., `mk2ninja CC=clang CFLAGS=-O0`). Overrides are baked into `build.ninja`; re-run `mk2ninja` to change them.

## What it converts

- **File targets** become Ninja `file` build statements with expanded macros and prerequisites.
- **`.PHONY` targets with recipes** become Ninja `task` rules in the `console` pool so they always run interactively when requested.
- **`.c.o` suffix rules** are inferred for `.o` targets without explicit recipes.
- **Sub-make goals** (`$(MAKE) target1 target2 && ...`) are lifted into Ninja prerequisites so Ninja schedules the build graph directly.
- **z/OS vs. POSIX `uname` branches** (`if uname -s | grep OS/390; then $(MAKE) ...; else $(MAKE) ...; fi`) are resolved for the current host, and `build.ninja` is tagged ISO8859-1 (CCSID 819) when compiled on z/OS in ASCII mode.

`mk2ninja` intentionally rejects non-POSIX extensions (such as `:=`, `?=`, `ifeq`, or GNU pattern rules) with an error instead of guessing.

## Development

```sh
make check         # run test suite
make format-check  # check clang-format
make tidy          # run clang-tidy
```

## License

MIT — see [LICENSE](LICENSE).
