{ pkgs-ollama, ... }:
{
  # Run local models through the discrete NVIDIA GPU when available.
  services.ollama = {
    enable = true;
    modelsDir = "/var/lib/ollama/models";
    host = "0.0.0.0";
    openFirewall = true;
    package = pkgs-ollama.ollama-cuda;
    environmentVariables = {
      OLLAMA_CONTEXT_LENGTH = "8192";
      OLLAMA_FLASH_ATTENTION = "1";
      OLLAMA_KV_CACHE_TYPE = "q8_0";
    };
  };
}
