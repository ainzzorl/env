# Local LLMs

Models run on `framework-desktop` and can be used from any machine on the home network.

A small proxy ([llama-swap](https://github.com/mostlygeek/llama-swap)) listens on port 8099. It loads a model when
something asks for it, replaces it when you ask for a different one, and unloads it after 30 idle minutes.

## Use

    pi --model local/qwen4-35b-a3b:high      # or local/mistral-5-nano, local/gpt-oss-120b, local/gpt-oss-20b, local/qwen3.8-flash-next, local/deepseek-v4-flash; or pick one with /model

The first message waits for the model to load: about 10 seconds for `qwen4-35b-a3b`, longer for the others.
Changing models unloads the current one, for every machine that is using it.

Optional, from any machine:

    llm-start qwen4-35b-a3b    # load it ahead of time
    llm-status                 # what is loaded
    llm-stop                   # unload now and free the memory

There is also a web page at http://framework-desktop.local:8099/ui/ (sign in with the key).

## Set up another machine

1. Install Pi, and clone this repo to `~/env`. If `.zshrc` isn't linked to this repo, source `.bashrc_functions` and
   `.bashrc_local` from your shell config.
2. On `framework-desktop`, find the key: `grep LOCAL_LLM_KEY ~/env/.bashrc_local`
3. Run `~/env/setup-local-llm.sh`, paste the key, and open a new terminal.

The script links `~/.pi/agent/models.json` to `pi/models.json` here (an existing file is kept as `models.json.bak`)
and saves the key in `.bashrc_local`, which git ignores. Never commit the key: this repo is public.

## Set up the server

    ~/env/setup-local-llm.sh server

This installs llama-swap in `~/.local/bin`, creates a key if there isn't one, and runs the proxy as a user service that
starts at boot. It needs podman, and the models in `~/models`:

    podman run --rm -it --userns=keep-id:uid=1000,gid=1000 --security-opt label=disable \
      -v ~/models:/models -e GUFO_MODELS_DIR=/models ghcr.io/gufo-org/toolboxes/gufo-runtime:0.44.0 \
      gufo model install qwen4-35b-a3b-q4        # or flash-next-q4
    uvx --from huggingface_hub hf download unsloth/DeepSeek-V4-Flash-0731-GGUF \
      --include 'UD-IQ2_XXS/*' --local-dir ~/models/deepseek-v4-flash
    uvx --from huggingface_hub hf download unsloth/NemoChonk-Nano-95B-A7B-Preview-GGUF \
      --include 'UD-Q4_K_XL/*' --local-dir ~/models/mistral-5-nano
    uvx --from huggingface_hub hf download unsloth/gpt-oss-120b-GGUF \
      --include 'UD-Q4_K_XL/*' --local-dir ~/models/gpt-oss-120b
    uvx --from huggingface_hub hf download unsloth/gpt-oss-20b-GGUF \
      --include 'gpt-oss-20b-UD-Q4_K_XL.gguf' --local-dir ~/models/gpt-oss-20b

The GPT OSS models use low, medium and high reasoning effort in Pi.

`qwen3.8-flash-next` (about 91 GiB) and `deepseek-v4-flash` (about 100 GiB) need a higher GPU memory limit, then a reboot:

    sudo grubby --update-kernel=ALL --args="ttm.pages_limit=27262976"

This allows 104 GiB. After the reboot, `cat /sys/module/ttm/parameters/pages_limit` should print 27262976.
To go back to the default later, run the same command with `--remove-args="ttm.pages_limit"` in place of `--args=...`.

## Change something

| What | Where |
|------|-------|
| Models, their settings, idle time (`globalTTL`) | `local-llm/llama-swap.yaml`, then `systemctl --user restart llama-swap` |
| What Pi offers | `pi/models.json` |
| Server name or port | `pi/models.json`, `_llm` in `.bashrc_functions`, `local-llm/llama-swap.service` |
| Key | `.bashrc_local` on every machine; on the server, then run `setup-local-llm.sh server` |

## When it doesn't work

- **Logs:** `journalctl --user -u llama-swap -f` on the server, and `podman logs -f llm-qwen4-35b-a3b` for a loaded model.
- **401:** the key is missing or wrong in this terminal. Check `.bashrc_local` and open a new terminal.
- **Can't connect:** the server may be asleep (`setup-night-suspend.sh` suspends it at 22:45), or this machine can't look up
  `.local` names. Try `ping framework-desktop.local`.
- **A model won't load:** something else is probably using the GPU memory, such as LM Studio or another model server.
  The proxy only manages its own models.

Traffic is plain HTTP, so only use this on a network you trust.
