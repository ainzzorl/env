#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
config="$script_dir/llama-swap.yaml"
llama_swap="${LLAMA_SWAP:-$HOME/.local/bin/llama-swap}"

if [[ ! -x "$llama_swap" ]]; then
  echo "llama-swap not found or not executable: $llama_swap" >&2
  exit 1
fi

mkdir -p "$HOME/.local/share/llama-swap"
"$llama_swap" -config "$config" -validate
systemctl --user restart llama-swap
echo "llama-swap restarted with $config"
