# Changelog

## 0.2.0

- zstd comes from the system when it has one, and otherwise from its source,
  which ships in `native/zstd` and is compiled on the first build: the
  prebuilt archives are gone. `[native.zstd] use = "bundled"` in a program's
  cryoconfig asks for the shipped version, 1.6.0, whatever the system has.
- Needs Cryo 1.1.0.

## 0.1.0

The first release.

- `compress`, `decompress` and `decompress_with_limit`: one call each;
  `compress_bound`, `min_level`, `max_level` and `DEFAULT_LEVEL`.
- `Compressor`: a compression context reused across frames, with the level,
  checksum, content-size and dictionary-ID flags, worker threads, window
  size, long-distance matching, strategy (`Strategy`), pledged size and any
  raw parameter; `compress` and `compress_into`. Freed when dropped.
- `Decompressor`: a decompression context, with a size limit per call and a
  window limit; `decompress`, `decompress_with_limit` and
  `decompress_into`. Reads concatenated frames and skips skippable ones.
- `Encoder` (a `Write`) and `Decoder` (a `Read`): streaming compression and
  decompression over the standard library's I/O traits, with `finish`,
  `flush` and `last_error`.
- Dictionaries: `train_dictionary`, `dictionary_id`, and the shared,
  prepared `CompressionDictionary` and `DecompressionDictionary`; contexts
  load them as bytes or use prepared ones.
- Frames: `FrameHeader`, `is_frame`, `is_skippable_frame`,
  `frame_content_size`, `frame_compressed_size`, `decompressed_size` and
  `frame_dictionary_id`.
- `ZstdError`, with zstd's error kind as an `ErrorCode`.
- `Zstd::ffi`: the complete raw binding of zstd 1.6.0's stable interface.
- zstd 1.6.0 ships built in, with worker threads, as static archives for
  Windows and for Linux (x86-64); nothing to install.
