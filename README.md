# FoundationDB Manager

A lightweight **Qt 6 / QML + C++20** GUI manager for **FoundationDB** using native event-driven C API callbacks (`fdb_future_set_callback`).

## Features

- **Async / Event-Driven Client:** Built on FoundationDB C API (`740`) with `fdb_future_set_callback` wired directly into Qt's event loop.
- **Data Browser & Pagination:** Range scan by prefix with `limit`, `snapshot`, `Hex`, `UTF-8`, and automatic **FDB Tuple** decoding/encoding (`("users", 42)`).
- **Detected Prefix Chips:** Quick subspace navigation inferred from decoded tuples or `/` / `:` separators.
- **Key/Value Editor & Safety:** Read-only mode by default, system keys toggle (`\xff/...`), one-click copy, single `Set` / `Delete`, **Clear Range** with confirmation, **Atomic Operations** (`add`, `bit_and`, `bit_or`, `bit_xor`, `max`, `min`), and **Batch Transactions**.
- **Cluster Status Dashboard:** Parsed metrics from `\xff\xff/status/json` with raw JSON view and optional 5-second auto-refresh.
- **Transaction & Database Options:** `timeout`, `retry_limit`, `size_limit`, `location_cache_size`, and `max_watches`.
- **Profiles, Export/Import & Audit Log:** Connection profiles stored via `QSettings`, lossless hex-based JSON export/import, and session audit log.

## Requirements

- **Qt 6** (`Core`, `Gui`, `Quick`, `QuickControls2`)
- **CMake >= 3.21**, **Ninja**, and a **C++20** compiler
- **Boost headers** (`boost/multiprecision/cpp_int.hpp` for `FdbTuple`)
- FoundationDB client library at `third_party/fdb/libfdb_c.so` (matching your cluster version, e.g., `7.4.x`)
- Local `fdb.cluster` file (ignored by git)

## Build

```bash
cmake -S . -B build -G Ninja -DCMAKE_PREFIX_PATH=/path/to/Qt/6.10.3/gcc_64
cmake --build build
./build/fdb-manager
```
