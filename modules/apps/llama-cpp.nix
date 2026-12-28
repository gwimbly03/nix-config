{ pkgs, ... }:

let
  llama = pkgs.llama-cpp.override { cudaSupport = true; };
  preset = (pkgs.formats.ini { }).generate "models-preset.ini" {
    "Qwen4-35B-A3B-Uncensored" = {
      hf-repo = "AtomicChat/Qwen4-35B-A3B-Uncensored-GGUF";
      hf-file = "Qwen4-35B-A3B-Uncensored-AD-Q4_K_M-00001-of-00002.gguf";
      ctx-size = 32768;
      flash-attn = "on";
      cache-type-k = "q8_0";
      cache-type-v = "q8_0";
    };
  };
in
{
  # No WantedBy target. Start manually with systemctl --user start llama-cpp.
  systemd.user.services.llama-cpp = {
    Unit.Description = "llama.cpp local inference server";
    Service = {
      ExecStart = "${llama}/bin/llama-server --host 127.0.0.1 --port 5030 --models-preset ${preset}";
      CacheDirectory = "llama.cpp";
      Environment = "LLAMA_CACHE=%C/llama.cpp";
    };
  };
}
