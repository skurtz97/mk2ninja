# mk2ninja

A small, standalone C23 program that converts POSIX, GNU, and BSD `Makefile`s into a `build.ninja` file.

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

- **Macros & operators:** `=`, `:=`, `::=`, `?=`, `+=`, both `$(NAME)` and `${NAME}` expansion, and automatic variables `$@`, `$<`, `$^`, `$*`, `$$`.
- **Conditionals:** GNU `ifeq`/`ifneq`/`ifdef`/`ifndef`/`else`/`endif` (including `else ifeq ...`) and BSD `.if`/`.elif`/`.ifdef`/`.ifndef`/`.else`/`.endif` (with `defined()`, `empty()`, `==`, `!=`, `&&`, `||`, `!`).
- **Includes:** GNU `include`/`-include`/`sinclude` and BSD `.include`/`.-include`/`.sinclude` (tracked automatically as inputs to `build.ninja`).
- **Rules:** File targets, `.PHONY` tasks (`pool = console`), GNU pattern rules (`build/%.o: src/%.c`), `.c.o` suffix rules, and order-only prerequisites (`|`, emitted as Ninja `||`).
- **Sub-make & z/OS:** `$(MAKE) target1 target2 && ...` goals are lifted into Ninja prerequisites, `if uname -s | grep OS/390; then $(MAKE) ...; else $(MAKE) ...; fi` branches are resolved for the current host, and `build.ninja` is tagged ISO8859-1 (CCSID 819) when compiled on z/OS in ASCII mode.

`mk2ninja` stops with a diagnostic on constructs it does not understand rather than guessing.

## Development

```sh
make check         # run test suite
make format-check  # check clang-format
make tidy          # run clang-tidy
```

## License

MIT — see [LICENSE](LICENSE).
