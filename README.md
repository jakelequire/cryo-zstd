# cryo-zstd

Zstandard compression from Cryo: a safe, typed layer over the zstd C library.

- **One call, or a context kept.** `Zstd::compress` and `Zstd::decompress`
  do the whole job; a `Compressor` or `Decompressor` keeps its settings and
  memory for many inputs, and frees both when it is dropped.
- **Streams of any size.** An `Encoder` is a `Write` and a `Decoder` is a
  `Read`, from the standard library's I/O traits, so files, sockets and
  buffered streams pass through them in constant memory.
- **Safe with data from outside.** `decompress_with_limit` stops at a size
  the caller chooses, whatever a frame claims, and the largest window a
  frame may make the decompressor hold has a limit too.
- **Dictionaries.** Train one from samples, prepare it once, and share it
  among any number of contexts and threads.
- **One error type.** Every fallible call returns `Result<T, ZstdError>`,
  carrying zstd's own error kind (as `ErrorCode`) and message.
- **The C interface is still there.** `Zstd::ffi` is the complete raw
  binding of zstd's stable interface, for anything this layer does not
  cover.

```cryo
import Zstd::{ ZstdError };
import std::collections::array::{ Array };
import std::collections::str::{ Str };

function round_trip(text: Str) -> Result<boolean, ZstdError> {
    const compressed: Array<u8> = Zstd::compress(text.as_bytes(), Zstd::DEFAULT_LEVEL)?;
    const restored: Array<u8> = Zstd::decompress(compressed.as_slice())?;
    return Result::Ok(restored.as_slice() == text.as_bytes());
}
```

## Adding it to a program

Name it in the program's cryoconfig, by the git repository it is published
in or by a `path` on this machine, with the versions accepted:

```ini
[dependencies]
cryo-zstd = { git = "https://github.com/jakelequire/cryo-zstd", version = "0.2" }
```

and import it by its namespace, `Zstd`:

```cryo
import Zstd::{ Compressor, Decoder, Decompressor, Encoder, ZstdError };
```

### The zstd library it links

The system's, when it has one (`libzstd-dev` on Debian and Ubuntu,
`mingw-w64-x86_64-zstd` in MSYS2). Otherwise the build compiles zstd 1.6.0,
whose source ships in `native/zstd`, worker threads included; the result is
kept in the machine's package cache, so it is compiled once. There is nothing
to install.

Versions of zstd write different frames for the same input, and all read each
other's. A program that wants the same version on every machine asks for the
shipped source in its cryoconfig:

```ini
[native.zstd]
use = "bundled"
```

The library needs Cryo 1.1.0 or later, on Windows or Linux (x86-64).

`Zstd::zstd_version()` says which version a program is running with.

## A tour

### One call

```cryo
const compressed: Array<u8> = Zstd::compress(data, 19)?;           // data: &Slice<u8>
const restored: Array<u8> = Zstd::decompress(compressed.as_slice())?;
const upload: Array<u8> = Zstd::decompress_with_limit(body, 1024 * 1024)?;
```

Levels run from 1 (fastest) to `Zstd::max_level()` (22, smallest output);
negative levels, down to `Zstd::min_level()`, are faster still, and
`Zstd::DEFAULT_LEVEL` is 3. Levels past the maximum are clamped to it.
`decompress` reads one frame or several one after another, joining their
contents, and skips skippable frames. `Zstd::compress_bound(n)` is the most
compressing `n` bytes can produce.

### Contexts

```cryo
mut compressor: Compressor = Compressor::with_level(9)?;
compressor.set_checksum(true)?;
for (message in messages.iterate_references()) {
    send(compressor.compress(message.as_bytes())?);
}
```

A context is costly to make and cheap to reuse: each call starts a fresh
frame with the same settings. A context is used by one caller at a time,
which its methods taking it mutably make the compiler enforce; a failed
call leaves it ready for the next one.

| `Compressor` setting | What it does |
| --- | --- |
| `set_level(level)` | the compression level |
| `set_checksum(on)` | a checksum of the content ends each frame, and is verified on decompression |
| `set_content_size(on)` | the header records the content size (on by default) |
| `set_dictionary_id(on)` | frames record their dictionary's ID (on by default) |
| `set_workers(count)` | compress on worker threads, for inputs of megabytes and more |
| `set_window_log(log)` | how far back matches reach, as a power of two |
| `set_long_distance_matching(on)` | find matches far back, for inputs that repeat at long range |
| `set_strategy(strategy)` | the match finder, overriding the level's |
| `set_pledged_size(size)` | promise the next streamed frame's size, so its header records it |
| `set_parameter(parameter, value)` | any of zstd's compression parameters, raw |

A `Decompressor` has `set_window_log_max(log)`, the largest window a frame
may make it hold (2^27, 128 MiB, by default; a frame needing more fails with
`ErrorCode::WindowTooLarge`), and `set_parameter`. Both have `compress_into`
or `decompress_into` for a buffer the caller provides, `reset_frame`,
`reset` (every setting back to its default) and `memory_size`.

### Streams

```cryo
function save(path: Path, data: &Slice<u8>) -> Result<(), IoError> {
    mut file: File = File::create(path)?;
    mut encoder: Encoder<File> = Encoder::new(&file, 19)?;
    encoder.write(data)?;
    return encoder.finish();
}

function load(path: Path) -> Result<Array<u8>, IoError> {
    mut file: File = File::open(path)?;
    mut decoder: Decoder<File> = Decoder::new(&file)?;
    mut data: Array<u8> = Array::new();
    decoder.read_to_end(&data)?;
    return Result::Ok(data);
}
```

An `Encoder` writes one frame, ended by `finish`, which reports any failure;
dropping an unfinished encoder finishes it quietly. `flush` pushes out what
was written so far as complete blocks, so the other end can decompress it.
A `Decoder` reads frames until its reader ends; a source that ends inside a
frame fails with `IoErrorKind::UnexpectedEof` and damaged data with
`InvalidData`. The I/O traits carry only an `IoErrorKind`, so both keep the
zstd failure behind it: `last_error()`. `Encoder::with_compressor` and
`Decoder::with_decompressor` stream with a context's settings and
dictionary. Like the standard library's buffered streams, both borrow the
writer or reader under them.

`examples/squeeze` is a small program that compresses and decompresses
files this way: `cryo build` it, then run
`build/squeeze compress <input> <output.zst> 19`.

### Dictionaries

```cryo
const trained: Array<u8> = Zstd::train_dictionary(&samples, 16 * 1024)?;   // samples: Array<Array<u8>>

const for_compression: CompressionDictionary = CompressionDictionary::new(trained.as_slice(), 3)?;
mut compressor: Compressor = Compressor::new()?;
compressor.use_dictionary(&for_compression)?;

const for_decompression: DecompressionDictionary = DecompressionDictionary::new(trained.as_slice())?;
mut decompressor: Decompressor = Decompressor::new()?;
decompressor.use_dictionary(&for_decompression)?;
```

Small inputs alike in kind (records, messages) compress far better against
a dictionary of what they share. A prepared dictionary is read-only and
shared: a context keeps its own share, so the dictionary may go out of scope
while the context is still using it, and any number of contexts on any
number of threads may use one. `load_dictionary(bytes)` gives a context a
dictionary directly, and any bytes at all work as a raw-content dictionary.
A frame compressed with a dictionary fails to decompress without it
(`ErrorCode::DictionaryWrong`).

### Frames

| Call | Says |
| --- | --- |
| `Zstd::is_frame(data)`, `is_skippable_frame(data)` | whether `data` starts with a frame (by its magic number) |
| `Zstd::frame_content_size(data)` | the first frame's content size, or `None` when it does not record it |
| `Zstd::frame_compressed_size(data)` | where the first frame ends |
| `Zstd::decompressed_size(data)` | the content sizes of all the frames, added up |
| `Zstd::frame_dictionary_id(data)` | the dictionary the frame needs |
| `FrameHeader::parse(data)` | all of the header: content size, window, checksum, dictionary, skippable |

### Errors

```cryo
match (Zstd::decompress(compressed)) {
    Result::Ok(data) => { use(data); }
    Result::Err(error) => {
        if (error.code() == Option::Some(ErrorCode::ChecksumMismatch)) {
            // the data was damaged in transit
        }
    }
}
```

`ZstdError::Failure` is a failure zstd reported; `code()` names its kind.
The other variants are this library's own: data that is not a frame, a frame
cut short, a size limit crossed, an allocation that failed. `is_corrupt_input()`
says whether the input is at fault (damaged, cut short, not zstd, or needing
another dictionary) rather than the program. Every variant prints a message
with `{error}`.

## Developing

```
cryo test                                # the library's tests
cd examples/squeeze && cryo build
```

The tests include frames written by zstd's own tools, from its release's
test data, in `tests/data/`. `native/README.md` says where `src/ffi.cryo`
and the bundled source come from and how to update them to a new zstd
release. The tests run on the bundled source.

## License

MIT; see `LICENSE`. The zstd source in `native/zstd` is © Meta
Platforms, Inc. and affiliates, under the BSD license in
`native/zstd/LICENSE`; so are the test frames in `tests/data/`.
