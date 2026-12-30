#!/usr/bin/env bash
set -euo pipefail

# 与官方 honk/build.sh 使用相同的 Rust 交叉编译环境。
stable=$(grep -oP '^channel\s*=\s*"\K[^"]+' rust-toolchain.toml)
nightly=$(grep -oP '^channel\s*=\s*"\K[^"]+' crates/honk-ebpf/rust-toolchain.toml)
rustup toolchain install "$stable" --profile minimal \
  --component rustfmt --component clippy --target aarch64-unknown-linux-musl
rustup toolchain install "$nightly" --profile minimal \
  --component rust-src --component llvm-tools

# shellcheck source=/dev/null
source .github/ci/pins.env
archive="$RUNNER_TEMP/bpf-linker.tar.zst"
curl -fsSL --retry 3 -o "$archive" \
  "https://github.com/aya-rs/bpf-linker/releases/download/v${BPF_LINKER_VERSION}/bpf-linker-x86_64-unknown-linux-musl.tar.zst"
echo "${BPF_LINKER_SHA256}  $archive" | sha256sum -c -
tar --zstd -xf "$archive" -C "${CARGO_HOME:-$HOME/.cargo}/bin" bpf-linker
bpf-linker --version
