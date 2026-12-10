# The native zstd library

Cryo builds link native code as prebuilt archives or system libraries; they
do not compile C. So this library ships Zstandard's C library already built,
the same version with the same options on every platform, and `cryoconfig`
links it (`[link.windows]` and `[link.unix]`). A program that uses the
library needs no zstd installed.

| File | What it is |
| --- | --- |
| `include/zstd.h`, `include/zdict.h`, `include/zstd_errors.h` | The public headers of the shipped zstd, which `src/ffi.cryo` is generated from. |
| `windows/libzstd.a` | The static archive for `x86_64-pc-windows-gnu`, cross-built with the mingw-w64 gcc. |
| `linux/libzstd.a` | The static archive for `x86_64-pc-linux-gnu`, built with gcc (position-independent). |
| `build-zstd.sh` | The script that builds both archives from the source release. |
| `LICENSE-zstd` | zstd's license (BSD), which covers the archives and the headers. |

The shipped version is **zstd 1.6.0**, from `zstd-1.6.0.tar.gz` (SHA-256
`2ba599ae2a257976278e7e71e998433a387bfd18aa7b78678229fd5d84f5e9b8`, as
published beside it on https://github.com/facebook/zstd/releases/tag/v1.6.0).
It is built as zstd's own Makefile builds its static library (the bundled
xxHash namespaced, no debug code, no decoding of the pre-1.0 legacy
formats), plus multithreading, so `Compressor.set_workers` compresses on
worker threads. On Linux that needs `pthread`, which `cryoconfig` names;
on Windows zstd uses the system's own threads.

## Moving to a new zstd release

1. Download the new `zstd-X.Y.Z.tar.gz` from
   https://github.com/facebook/zstd/releases, check its SHA-256 against the
   `.sha256` file published beside it, and unpack it.
2. On Linux (WSL works), with gcc, ar and the mingw-w64 cross compiler
   (`gcc-mingw-w64-x86-64` on Debian and Ubuntu), build both platforms'
   archives; this also copies the new headers into `include/`:

   ```
   native/build-zstd.sh <zstd source> linux
   native/build-zstd.sh <zstd source> windows
   ```

3. Regenerate the bindings. In an empty directory write a `cryo-vendor.json`:

   ```json
   {
     "name": "Zstd",
     "binding_source": "headers",
     "headers": ["<absolute path to>/native/include/zstd.h",
                 "<absolute path to>/native/include/zdict.h",
                 "<absolute path to>/native/include/zstd_errors.h"],
     "link": { "system": ["zstd"] }
   }
   ```

   and run `cryo vendor <that directory>`; it prints where it wrote
   `Zstd.cryo`. Replace everything in `src/ffi.cryo` from its `namespace`
   line down with the generated file from its `namespace` line down, and
   change that line to `namespace Zstd::ffi;`.
4. Make the hand edits: `ZSTD_CONTENTSIZE_UNKNOWN` and
   `ZSTD_CONTENTSIZE_ERROR` (C's `(0ULL - 1)` and `(0ULL - 2)`) are generated
   as `i32`; write both as `u64`, with `as u64` on their values.
5. Copy the release's `tests/golden-decompression/*.zst` into
   `tests/data/golden/` and `tests/golden-decompression-errors/*.zst` into
   `tests/data/golden-errors/`, and its `LICENSE` to `native/LICENSE-zstd`.
6. Update the version and hash in this file, the version in `src/ffi.cryo`'s
   header, the version test in `tests/one_shot_tests.cryo`, the README and
   the changelog, and run `cryo test` on both platforms.

`ZSTD_LIB_VERSION` and `ZSTD_VERSION_STRING` are macros built from other
macros, which binding generation skips; `Zstd::zstd_version()` asks the
library instead.
