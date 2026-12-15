#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Bootstrap a test-only consumer from the pinned controller checkout.
set -euo pipefail
controller=$(realpath "${1:?Controller source required}")
output=$(realpath -m "${2:?Validator path required}")
cd "$(dirname "$0")/.."
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$PWD/.work/target}"
export CARGO_PROFILE_DEV_DEBUG=0 CARGO_PROFILE_TEST_DEBUG=0 RUSTFLAGS=-Dwarnings
core=(--locked --manifest-path "$controller/Cargo.toml" -p rpt-advanced-core --lib)
cargo test "${core[@]}" -- messages
cargo build "${core[@]}"
mkdir -p "$(dirname "$output")"
rustc --edition 2024 -D warnings -L "dependency=$CARGO_TARGET_DIR/debug/deps" \
    --extern "rpt_advanced_core=$CARGO_TARGET_DIR/debug/librpt_advanced_core.rlib" \
    tests/validator.rs -o "$output"
