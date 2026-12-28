{ pkgs, uname, ... }:
let
  sd = pkgs.stable-diffusion-cpp.override { cudaSupport = true; };
  weights =
    repo: revision: file: sha256:
    pkgs.fetchurl {
      url = "https://huggingface.co/${repo}/resolve/${revision}/${file}";
      inherit sha256;
    };
in
{
  # Only expose image generation. Do not enable llama.cpp's general agent tools.
  services.llama-cpp.settings = {
    cors-origins = "http://localhost:5030,http://127.0.0.1:5030,http://localhost:8080,http://127.0.0.1:8080,https://megatronus.tail408cbd.ts.net";
    mcp-servers-config = toString (
      pkgs.writeText "qwen-tools.json" (
        builtins.toJSON {
          mcpServers.qwen = {
            command = "${pkgs.python3}/bin/python3";
            args = [
              "-I"
              "${./qwen-image-tool.py}"
            ];
            timeout_ms = 680000;
          };
        }
      )
    );
  };

  systemd.services.qwen-image = {
    description = "Local Qwen Image Turbo web interface";
    wantedBy = [ "multi-user.target" ];
    after = [ "llama-cpp.service" ];
    environment = {
      CUDA_CACHE_DISABLE = "1";
      SD_CLI = "${sd}/bin/sd-cli";
      DENOISER =
        weights "AtomicChat/Qwen-Image-2.1-Turbo-GGUF" "cbcb9ff83b17e1eeef693479a8d34cea355a0ee4"
          "Qwen-Image-2.1-Turbo-AD-Q4_K.gguf"
          "4bb73c53cbe284bbd6d69b9fdc59539c531f0389dd2aa567663d777f8130bc59";
      ENCODER =
        weights "AtomicChat/Qwen-Image-2.1-Turbo-Uncensored-GGUF" "881a778e306c44920e42536def3e52c3a3ecc7cd"
          "Qwen-Image-2.1-Turbo-Uncensored-AD-Q4_K.gguf"
          "8123f36d2b3e562deef164dffdae33bdb1d152797ad10bb630827eaa7bce795d";
      VAE =
        weights "Comfy-Org/Qwen-Image-2.1" "aacf31a6d48e707f352ecba714cee0680da3479b"
          "vae/qwen_image_2.1_vae_bf16.safetensors"
          "bb21f7473051e1ac368515dd3f2e15cd44d7a11748ee8823e1ddca3e4876b7c9";
    };
    serviceConfig = {
      User = uname;
      ExecStart = "${pkgs.python3}/bin/python3 -I ${./qwen-image.py}";
      RuntimeDirectory = "qwen-image";
      RuntimeDirectoryMode = "0700";
      Restart = "on-failure";
      RestartSec = 5;
      PrivateTmp = true;
      ProtectHome = true;
      ProtectSystem = "strict";
      NoNewPrivileges = true;
      IPAddressDeny = "any";
      IPAddressAllow = "localhost";
    };
  };
}
