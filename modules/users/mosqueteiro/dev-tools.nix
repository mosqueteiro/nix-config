{ den, ... }: {
  den.aspects.mosqueteiro.provides.dev-tools = {
    includes = [
      den.aspects.stable-nixpkgs
      den.aspects.local-pkgs
    ];

    homeManager = { pkgs, ... }: {
      home.packages = [
        pkgs.stable.neovim
        pkgs.ripgrep
        pkgs.ghostscript
        pkgs.tectonic
        pkgs.imagemagick
        pkgs.mermaid-cli
        pkgs.jq
        pkgs.yq
        pkgs.sqlite
        pkgs.tlrc
        pkgs.gh
        pkgs.python314
        pkgs.nodejs_24
        pkgs.go
        pkgs.nil
        pkgs.nixd
        pkgs.nixfmt
        pkgs.tree
        pkgs.fd
        pkgs.devenv
        pkgs.allium-tools
        pkgs.mojo
      ];
    };
  };

  den.aspects.mosqueteiro.provides.ai-agents = {
    # includes = [
    #   den.aspects.allow-unfree
    # ];

    homeManager = { pkgs, ... }: {
      home.packages = [
        pkgs.opencode
        # pkgs.antigravity-cli
        # pkgs.antigravity-hub
      ];
    };
  };
}
