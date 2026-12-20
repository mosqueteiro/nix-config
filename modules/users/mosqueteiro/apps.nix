{ den, ... }: {
  den.aspects.mosqueteiro.provides.apps = {
    includes = [
      den.aspects.allow-unfree
    ];

    homeManager = { pkgs, ... }: {
      home.packages = [
        pkgs.brave
        pkgs.bitwarden-desktop
        pkgs.signal-desktop
        pkgs.discord
      ];
    };
  };
}
