#!/usr/bin/env bash

set -exuo pipefail
cd "$(dirname "$0")/.."

cargo fmt --all
cargo clippy --locked --workspace --all-targets --fix --allow-dirty --allow-staged -- -D warnings
cargo fmt --all

# Fixes are applied locally; in CI (a clean checkout) any fix means unformatted or lint-failing code.
if [[ -n ${CI:-} ]]; then
    git diff --exit-code
else
    git status -s
fi
