{
  den,
  inputs,
  ...
}:
{
  den.aspects.frameworkDesktop = {
    includes = [
      den.provides.hostname
      den.aspects.locale-denver
      den.aspects.allow-unfree
      den.aspects.desktop
      den.aspects.plasma6-desktop
      den.aspects.gaming
      den.aspects.common-cli
      den.aspects.modular-ai
      den.aspects.lemonade
      den.aspects.virtualisation
    ];
    nixos =
      { pkgs, ... }:
      {
        imports = [
          ./_hardware/hardware-configuration.nix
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
}
