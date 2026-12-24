{ lib, ... }:

{
  security = {
    sudo.enable = false;
    sudo-rs = {
      enable = true;
      execWheelOnly = true;
      extraConfig = ''
        Defaults !pwfeedback
        Defaults timestamp_timeout=5
      '';
    };

    # Yeni dosyalar yalnizca sahibine acik; deger login.defs'teki UMASK=077'den gelir.
    pam.enableUMask = true;
    pam.services.su.requireWheel = true;

    # Kullanilmayan ayricalikli ikililer.
    wrappers = lib.genAttrs [ "chsh" "newgrp" "sg" "newuidmap" "newgidmap" ] (_: {
      enable = false;
    });
  };
}
