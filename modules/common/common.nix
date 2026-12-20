{ den, inputs, ... }: {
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

  den.aspects.local-pkgs =
    let
      localOverlay = final: prev: {
        allium-tools = inputs.allium-tools.packages.${final.system}.default;
        # Official stable SDK with MAX/GPU support; see mojo-source below.
        mojo = final.callPackage ../../pkgs/mojo-max { };
        mojo-source = final.callPackage ../../pkgs/mojo { };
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
      # HM-only: nothing host-side consumes this overlay (mojo, discord,
      # allium-tools are all user-scope; see the two-layer doctrine in
      # ARCHITECTURE.md). The nixos half was removed for den v0.20.0's
      # user-aspects migration (#694) — user nixos content no longer
      # reaches the host.
      homeManager =
        { ... }:
        {
          nixpkgs.overlays = [ localOverlay ];
        };
    };

  den.aspects.common-cli = {
    nixos = { pkgs, ... }: {
      environment.variables.EDITOR = "vim";
      environment.systemPackages = [
        pkgs.fastfetch
        pkgs.jq
        pkgs.vim
        pkgs.unzip
        pkgs.wget
        pkgs.nixfmt
        pkgs.npins
        pkgs.git
        pkgs.gcc
        pkgs.gnumake
        pkgs.sqlite
      ];
    };
  };
}
