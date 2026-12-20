{ den, lib, ... }: {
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
      den.aspects.mosqueteiro.provides.apps
      den.aspects.mosqueteiro.provides.dev-tools
      den.aspects.mosqueteiro.provides.ai-agents
      den.aspects.mosqueteiro.provides.wezterm
    ];
    user = { ... }: {
      description = "Mosqueteiro";
    };

    homeManager =
      { pkgs, ... }:
      {
        home.sessionVariables.EDITOR = "nvim";
        home.packages = [
          pkgs.nerd-fonts.daddy-time-mono
          pkgs.pandoc
          pkgs.poppler-utils
          pkgs.qpdf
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
