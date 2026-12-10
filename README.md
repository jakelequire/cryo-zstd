# cryo-zstd

A Cryo library.

## Use

A program names it in its cryoconfig, by the git repository it is
published in (or by a `path` on this machine), with the versions it accepts:

```
[dependencies]
cryo-zstd = { git = "https://example.com/you/cryo-zstd", version = "0.1" }
```

and imports it by its namespace, `cryo_zstd`:

```
import cryo_zstd;

const sum: int = cryo_zstd::add(2, 3);
```

## Version

The library's version is the `version` under `[lib]` in its cryoconfig.
A program that writes `version = "0.1"` accepts 0.1.0 and every later 0.1.x.

## Develop

```
cryo build
cryo test
```
