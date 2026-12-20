{ ... }: {
  den.aspects.gaming = {
    nixos =
      { ... }:
      {
        programs.gamescope.enable = true;
        programs.steam.enable = true;
      };
  };

}
