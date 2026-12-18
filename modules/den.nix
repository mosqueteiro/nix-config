{
  inputs,
  den,
  lib,
  ...
}:
{
  imports = [ inputs.den.flakeModule ];

  den.schema.user.classes = lib.mkDefault [ "homeManager" ];

  den.default.homeManager.home.stateVersion = "25.11";

  den.hosts.x86_64-linux.frameworkDesktop.users = {
    mosqueteiro = { };
  };

  den.aspects.frameworkDesktop = {
    includes = [
      den.provides.hostname
      den.aspects.locale-denver
      den.aspects.allow-unfree
      den.aspects.desktop
      den.aspects.plasma6-desktop
      den.aspects.developer-tools
      den.aspects.gaming
      den.aspects.modular-ai
      den.aspects.lemonade
      den.aspects.local-pkgs
      den.aspects.virtualisation
    ];
    nixos =
      { pkgs, ... }:
      {
        imports = [
          ./hosts/framework-desktop/_hardware/hardware-configuration.nix
          inputs.nixos-hardware.nixosModules.framework-desktop-amd-ai-max-300-series
        ];

        # Bootloader. systemd initrd is now unconditional (scripted initrd removed in nixpkgs 27.05pre)
        boot.loader.systemd-boot.enable = true;
        boot.loader.efi.canTouchEfiVariables = true;
        boot.initrd.systemd = {
          tpm2.enable = true;
          fido2.enable = true;
        };

        boot.initrd.luks.devices."luks-73982fd7-f423-475c-972e-83a2f8de521a".crypttabExtraOpts = [
          "fido2-device=auto"
        ];

        security.tpm2.enable = true;

        zramSwap.enable = true;

        services.fwupd.enable = true;

        nix.settings.auto-optimise-store = true;

        # Enable networking
        networking.networkmanager.enable = true;

        # Configure network proxy if necessary
        # networking.proxy.default = "http://user:password@proxy:port/";
        # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

        programs.nh = {
          enable = true;
          clean.enable = true;
          clean.extraArgs = "--keep-since 14d --keep 7";
        };

        environment.systemPackages = [
          pkgs.btop-rocm
        ];

        # Linker shim for precompiled binaries not built for NixOS
        programs.nix-ld = {
          enable = true;
          libraries = [ pkgs.icu ];
        };

        # devShell framework
        nix.settings = {
          experimental-features = [
            "nix-command"
            "flakes"
          ];
          substituters = [ "https://nix-amd-ai.cachix.org" ];
          trusted-public-keys = [
            "nix-amd-ai.cachix.org-1:F4OU4vw/lV2oiG6SBHZ+nqjl4EFJuqI4X9A7pvaBmhQ="
          ];
        };
        programs.direnv = {
          enable = true;
          nix-direnv = {
            enable = true;
          };
        };

        # This value determines the NixOS release from which the default
        # settings for stateful data, like file locations and database versions
        # on your system were taken. It‘s perfectly fine and recommended to leave
        # this value at the release version of the first install of this system.
        # Before changing this value read the documentation for this option
        # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
        system.stateVersion = "25.11"; # Did you read the comment?
      };
  };

  den.aspects.allow-unfree = {
    nixos = { ... }: {
      nixpkgs.config.allowUnfree = true;
    };

    homeManager = { ... }: {
      nixpkgs.config.allowUnfree = true;
    };
  };

  den.aspects.locale-denver = {
    nixos = { ... }: {
      # Set your time zone.
      time.timeZone = "America/Denver";

      # Select internationalisation properties.
      i18n.defaultLocale = "en_US.UTF-8";

      i18n.extraLocaleSettings = {
        LC_ADDRESS = "en_US.UTF-8";
        LC_IDENTIFICATION = "en_US.UTF-8";
        LC_MEASUREMENT = "en_US.UTF-8";
        LC_MONETARY = "en_US.UTF-8";
        LC_NAME = "en_US.UTF-8";
        LC_NUMERIC = "en_US.UTF-8";
        LC_PAPER = "en_US.UTF-8";
        LC_TELEPHONE = "en_US.UTF-8";
        LC_TIME = "en_US.UTF-8";
      };
    };
  };

  # HM-only: pkgs.stable has exactly one consumer (pkgs.stable.neovim in the
  # user's homeManager block). The nixos half was removed for den v0.20.0's
  # user-aspects migration (#694): nixos content on a user aspect no longer
  # reaches the host, and nothing used it there.
  den.aspects.stable-nixpkgs = {
    homeManager =
      { ... }:
      {
        nixpkgs.overlays = [
          (final: prev: {
            stable = import inputs.nixpkgs-stable {
              system = prev.stdenv.hostPlatform.system;
            };
          })
        ];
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

  den.aspects.gaming = {
    nixos =
      { ... }:
      {
        programs.gamescope.enable = true;
        programs.steam.enable = true;
      };
  };

  den.aspects.local-pkgs =
    let
      localOverlay = final: prev: {
        allium-tools = inputs.allium-tools.packages.${final.system}.default;
        # Official stable SDK with MAX/GPU support; see mojo-source below.
        mojo = final.callPackage ../pkgs/mojo-max { };
        mojo-source = final.callPackage ../pkgs/mojo { };
        # Discord 1.0.171 replaced the legacy module updater; the client
        # refuses to load the store modules unless build_info.json sets
        # disableUpdater + localModulesRoot (nixpkgs#587050). Upstream fix
        # nixpkgs#596428 is newer than our channel snapshot (478c8314389e).
        # Drop this override when the nixpkgs pin moves past it.
        discord = prev.discord.override {
          unwrappedDiscord = prev.discord.unwrappedDiscord.overrideAttrs (old: {
            nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ final.jq ];
            postInstall = (old.postInstall or "") + ''
              for app in $out/opt/*/; do
                jq --arg root "''${app}modules" '. + { disableUpdater: true, localModulesRoot: $root }' \
                  "$app/resources/build_info.json" > build_info.json
                install -m444 build_info.json "$app/resources/build_info.json"
              done
            '';
          });
        };
      };
    in
    {
      nixos =
        { ... }:
        {
          nixpkgs.overlays = [ localOverlay ];
        };
      homeManager =
        { ... }:
        {
          nixpkgs.overlays = [ localOverlay ];
        };
    };

  den.aspects.mosqueteiro = {
    includes = [
      den.provides.define-user
      den.provides.primary-user
      (den.provides.user-shell "zsh")
      # allow-unfree stays on the user: its homeManager half authorizes unfree
      # packages (discord, bitwarden-desktop) in the HM scope. Its nixos half
      # no longer reaches the host (den v0.20.0, #694) — the host includes it
      # directly. local-pkgs is here for its HM half: the overlay that makes
      # pkgs.allium-tools (upstream flake packages) available in HM.
      den.aspects.allow-unfree
      den.aspects.local-pkgs
      den.aspects.wezterm
      den.aspects.stable-nixpkgs
    ];
    user = { ... }: {
      description = "Mosqueteiro";
    };

    homeManager =
      { pkgs, ... }:
      {
        home.sessionVariables.EDITOR = "nvim";
        home.packages = [
          pkgs.brave
          pkgs.vim
          pkgs.stable.neovim
          pkgs.allium-tools
          pkgs.ripgrep
          pkgs.nerd-fonts.daddy-time-mono
          pkgs.python314
          pkgs.nodejs_24
          pkgs.go
          pkgs.gh
          pkgs.nil
          pkgs.nixd
          pkgs.nixfmt
          pkgs.opencode
          pkgs.bitwarden-desktop
          pkgs.tree
          pkgs.signal-desktop
          pkgs.discord
          pkgs.devenv
          pkgs.pandoc
          pkgs.poppler-utils
          pkgs.qpdf
          pkgs.yq
        ];

        programs = {
          git = {
            enable = true;
            settings.user = {
              name = "mosqueteiro";
              email = "nat3.th3.gr3at@gmail.com";
            };
          };

          zsh = {
            enable = true;
            enableCompletion = true;
            autosuggestion.enable = true;
            syntaxHighlighting.enable = true;
            initContent = lib.mkOrder 600 ''
              bindkey -v
              export KEYTIMEOUT=1
            '';

            shellAliases = {
              den-build = "nixos-rebuild build --file ~/nix-config/ -A nixosConfigurations.frameworkDesktop";
              den-test = "sudo nixos-rebuild test --file ~/nix-config/ -A nixosConfigurations.frameworkDesktop";
              den-suwitch = "sudo nixos-rebuild switch --file ~/nix-config/ -A nixosConfigurations.frameworkDesktop";
              cd = "z";
            };

            # initExtra = ''
            #   local_file=~/.local/share/zsh/something.zsh
            #   if [ -f $local_file ]; then
            #     source $local_file
            #   fi
            # '';
          };

          starship = {
            enable = true;
            settings = pkgs.lib.importTOML ./starship.toml;
          };

          fzf = {
            enable = true;
            enableBashIntegration = true;
            enableZshIntegration = true;
          };

          zoxide = {
            enable = true;
            enableZshIntegration = true;
            enableBashIntegration = true;
          };

          btop = {
            enable = true;
            package = pkgs.btop-rocm;
            settings = {
              color_theme = "monokai";
              vim_keys = true;
            };
          };
        };
      };
  };
}
