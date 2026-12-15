# The bundled zstd source

`cryoconfig`'s `[native.zstd]` section links the system's zstd, or compiles
the source here when the system has none.

| File | What it is |
| --- | --- |
| `zstd/lib/` | The source of zstd's library, unchanged: the `.c`, `.h` and `.S` files of its `lib` directory, without the decoders of the pre-1.0 formats. |
| `zstd/LICENSE` | zstd's license (BSD), which covers that source. |

It is **zstd 1.6.0**, from `zstd-1.6.0.tar.gz` (SHA-256
`2ba599ae2a257976278e7e71e998433a387bfd18aa7b78678229fd5d84f5e9b8`, as
published beside it on https://github.com/facebook/zstd/releases/tag/v1.6.0).
The macros in `cryoconfig` are those zstd's own Makefile builds its static
library with (the bundled xxHash namespaced, no debug code, no decoding of
the pre-1.0 formats), plus multithreading, so `Compressor.set_workers`
compresses on worker threads. On Linux that needs `pthread`, which
`cryoconfig` names; on Windows zstd uses the system's own threads.

## Moving to a new zstd release

1. Download the new `zstd-X.Y.Z.tar.gz` from
   https://github.com/facebook/zstd/releases, check its SHA-256 against the
   `.sha256` file published beside it, and unpack it.
2. Replace `zstd/lib` with the release's `.c`, `.h` and `.S` files from `lib/`
   and its `common`, `compress`, `decompress` and `dictBuilder` directories,
   and `zstd/LICENSE` with its `LICENSE`.
3. Regenerate the bindings. In an empty directory write a `cryo-vendor.json`:

   ```json
   {
     "name": "Zstd",
     "binding_source": "headers",
     "headers": ["<absolute path to>/native/zstd/lib/zstd.h",
                 "<absolute path to>/native/zstd/lib/zdict.h",
                 "<absolute path to>/native/zstd/lib/zstd_errors.h"],
     "link": { "system": ["zstd"] }
   }
   ```

   and run `cryo vendor <that directory>`; it prints where it wrote
   `Zstd.cryo`. Replace everything in `src/ffi.cryo` from its `namespace`
   line down with the generated file from its `namespace` line down, and
   change that line to `namespace Zstd::ffi;`.
4. Copy the release's `tests/golden-decompression/*.zst` into
   `tests/data/golden/` and `tests/golden-decompression-errors/*.zst` into
   `tests/data/golden-errors/`.
5. Update the version and hash in this file, the version in `src/ffi.cryo`'s
   header, the version test in `tests/one_shot_tests.cryo`, the README and
   the changelog, and run `cryo test` on both platforms.

`ZSTD_LIB_VERSION` and `ZSTD_VERSION_STRING` are macros built from other
macros, which binding generation skips; `Zstd::zstd_version()` asks the
library instead.
