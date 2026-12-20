{ den, inputs, ... }: {
  den.aspects.nix-amd-ai = {
    nixos =
      { ... }:
      {
        imports = [ inputs.nix-amd-ai.nixosModules.default ];

        hardware.amd-npu = {
          enable = true;
          enableNPU = true;
          enableVulkan = true;
          enableROCm = true;
          # enableFastFlowLM = false;
          # enableImageGen = false;

          gpuMemory = {
            ttmSizeGiB = 120; # GTT pool ceiling  → ttm pages_limit
            pagePoolSizeGiB = 120; # pre-cached pool   → ttm page_pool_size
          };
        };

        users.users.mosqueteiro.extraGroups = [
          "video"
          "render"
        ];
      };
  };

  den.aspects.lemonade = {
    includes = [ den.aspects.nix-amd-ai ];

    nixos =
      { ... }:
      {
        hardware.amd-npu = {
          enableLemonade = true;
          lemonade = {
            user = "mosqueteiro";
            desktopApp.enable = false;
          };
        };
      };
  };

  den.aspects.ollama = {
    includes = [
      den.aspects.strix-halo-gpu
    ];
    nixos = { pkgs, ... }: {
      services.ollama = {
        enable = true;
        package = pkgs.ollama-rocm;
        loadModels = [
          "gemma4:e4b"
        ];
      };

      services.open-webui.enable = true;
    };
  };

  den.aspects.modular-ai = {
    includes = [ den.aspects.strix-halo-gpu ];
    nixos =
      { pkgs, ... }:
      {
        # System Packages
        environment.systemPackages = with pkgs; [
          pixi
        ];

        # Environment for Modular (MAX & Mojo) via Pixi
        programs.nix-ld = {
          enable = true;
          # Add standard libraries that pre-compiled conda/pixi binaries need
          libraries = with pkgs; [
            stdenv.cc.cc.lib
            zlib
            rocmPackages.rocm-runtime # Provides libhsa-runtime64.so.1
            rocmPackages.clr # Provides libamdhip64.so
            rocmPackages.clr.icd # OpenCL/HIP ICDs
          ];
        };
      };
  };
}
