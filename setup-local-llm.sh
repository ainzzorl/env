#!/usr/bin/env bash
# ./setup-local-llm.sh          connect Pi on this machine to the local models
# ./setup-local-llm.sh server   also run the model server here
# See docs/local-llm.md.
set -euo pipefail
env_dir="$HOME/env"; local_rc="$env_dir/.bashrc_local"
version=286; sha=b92b461f4b2603f894e916acddfb6199b47a742407bcfde4354c130b0c237d1a

key="$(sed -n "s/^export LOCAL_LLM_KEY=//p" "$local_rc" 2>/dev/null | tail -n 1)"
if [ -z "$key" ]; then
  if [ "${1:-}" = server ]; then key="$(openssl rand -hex 24)"
  else read -rsp "LOCAL_LLM_KEY (from .bashrc_local on the server): " key; echo; fi
  [ -n "$key" ] || { echo "No key given" >&2; exit 1; }
  printf '\nexport LOCAL_LLM_KEY=%s\n' "$key" >> "$local_rc"
  echo "Saved the key in $local_rc"
fi

target="$HOME/.pi/agent/models.json"; mkdir -p "$(dirname "$target")"
if [ -e "$target" ] && [ ! -L "$target" ]; then mv "$target" "$target.bak"; echo "Kept your old config as $target.bak"; fi
ln -sfn "$env_dir/pi/models.json" "$target"
echo "Linked $target"

if [ "${1:-}" = server ]; then
  mkdir -p "$HOME/.local/share/llama-swap"
  if ! "$HOME/.local/bin/llama-swap" -version 2>/dev/null | grep -qw "v\?$version"; then
    tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
    curl -fL --retry 5 -o "$tmp/ls.tgz" "https://github.com/mostlygeek/llama-swap/releases/download/v$version/llama-swap_${version}_linux_amd64.tar.gz"
    echo "$sha  $tmp/ls.tgz" | sha256sum -c -
    tar xzf "$tmp/ls.tgz" -C "$tmp" llama-swap
    install -Dm755 "$tmp/llama-swap" "$HOME/.local/bin/llama-swap"
  fi
  mkdir -p "$HOME/.config"
  (umask 077; echo "LOCAL_LLM_KEY=$key" > "$HOME/.config/local-llm.env")
  systemctl --user enable "$env_dir/local-llm/llama-swap.service"
  systemctl --user restart llama-swap
  loginctl enable-linger   # keep it running when nobody is logged in
  echo "Model server is running on port 8099"
fi
echo "Open a new terminal, or run: source $local_rc"
