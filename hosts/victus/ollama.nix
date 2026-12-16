# Ollama on the Victus — the nixpkgs CUDA build on the RTX 3050 (4 GiB), bound
# to loopback. Restored 2026-12-16 on his word ("add ollama with it's stuff and
# add mimo-v2.6 model"), having been removed from `hosts/victus/default.nix` on
# 2026-11-14. Two things are deliberate:
#
#   * `mimo-v2.6` is Xiaomi MiMo's 9B code/agent model (Q4_K_M, ~6.6 GB). It
#     needed Ollama ≥ 0.40.15; nixpkgs carries 0.40.21, so the pinned source
#     build that used to live in `pkgs/ollama.nix` is no longer needed.
#   * `:11434` is loopback-only (`openFirewall = false`, no firewall rule). The
#     consumer is opencode running on this laptop.
#
# Generation on a 4 GiB card is KV-cache bound, not weight bound: q8_0 halves
# the cache so more layers stay on the die, and it requires flash attention.
# The 16k context is sized for this rig — q8 KV ≈ 1.2 GB at 9B, which leaves
# ~2.5 GB of VRAM for weight layers. Do not raise it without measuring.
{pkgs, ...}: {
  services.ollama = {
    enable = true;
    package = pkgs.ollama-cuda;

    host = "127.0.0.1";
    port = 11434;

    environmentVariables = {
      OLLAMA_CONTEXT_LENGTH = "16384";
      OLLAMA_MAX_LOADED_MODELS = "1"; # one resident model, never two
      OLLAMA_NUM_PARALLEL = "1"; # a laptop, not a server; slots multiply KV
      OLLAMA_FLASH_ATTENTION = "1";
      OLLAMA_KV_CACHE_TYPE = "q8_0";
      # opencode prompts arrive in bursts; loading 6.6 GB between two of them
      # is worse than holding the VRAM for half an hour.
      OLLAMA_KEEP_ALIVE = "30m";
    };

    # Pulled by `ollama-model-loader.service` once the server is up; a later
    # boot re-pulls nothing. qwen is the fast default, gemma the stronger
    # prose/vision one, mimo the code/agent one he asked for.
    # `syncModels` stays at its default (false), so a model pulled by hand is
    # never deleted by a rebuild.
    loadModels = [
      "qwen3.5:4b"
      "gemma4:e4b"
      "mimo-v2.6"
    ];

    # Deliberately not `openFirewall`: that would put an unauthenticated model
    # server on every interface, including the house Wi-Fi.
    openFirewall = false;
  };

  # The CLI is in the service package, but only `ollama` on PATH makes it
  # usable from a shell (`ollama run …`, `ollama ps`).
  environment.systemPackages = [pkgs.ollama-cuda];
}
