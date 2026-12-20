{
  inputs,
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

  # Adopt den v0.20.0's user-aspects semantics (#694) now instead of riding
  # the transition default to its 2027-01-01 expiry: user aspects' nixos
  # content never reaches the host. User aspects in this repo are HM-only
  # (two-layer doctrine); a future aspect that accidentally grows a nixos
  # half should fail loudly here, not silently deliver until the deadline.
  den.migrations.user-host-content.acknowledged = true;
}
