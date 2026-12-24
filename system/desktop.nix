{ pkgs, ... }:

{
  programs.labwc.enable = true;

  xdg.portal.config.labwc = {
    default = [
      "wlr"
      "gtk"
    ];
    "org.freedesktop.impl.portal.Inhibit" = "none";
  };

  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    QT_QPA_PLATFORM = "wayland;xcb";
  };

  services = {
    flatpak.enable = true;
    speechd.enable = false;

    pipewire = {
      enable = true;
      alsa.enable = true;
      pulse.enable = true;

      wireplumber.extraConfig."10-disable-unused"."wireplumber.profiles".main = {
        "hardware.bluetooth" = "disabled";
        "monitor.alsa-midi" = "disabled";
      };
    };
  };
  security.rtkit.enable = true;

  fonts = {
    enableDefaultPackages = false;
    packages = with pkgs; [
      inter
      noto-fonts
      nerd-fonts.symbols-only
      jetbrains-mono
    ];

    fontconfig = {
      subpixel.rgba = "rgb";
      defaultFonts = {
        sansSerif = [ "Noto Sans" ];
        serif = [ "Noto Serif" ];
        monospace = [
          "JetBrains Mono"
          "Symbols Nerd Font Mono"
          "Noto Sans Mono"
        ];
        emoji = [ ];
      };
    };
  };
}
