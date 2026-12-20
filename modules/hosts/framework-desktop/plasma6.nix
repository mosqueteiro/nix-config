{ den, ... }: {
  den.aspects.plasma6-desktop = {
    nixos = { ... }: {
      # X11 & Desktop
      services.xserver.enable = true;
      services.xserver.xkb = {
        layout = "us";
        variant = "";
      };

      services.displayManager.sddm.enable = true;
      services.displayManager.sddm.settings = {
        General = {
          Numlock = "on";
        };
      };

      services.desktopManager.plasma6.enable = true;

      # Login service - fix powerbutton off from sleep
      services.logind.settings.Login.HandlePowerKey = "ignore";

      # Temporary: debug logging to identify who orders poweroff on wake from sleep
      services.logind.settings.Login.Debug = true;
    };
  };
}
