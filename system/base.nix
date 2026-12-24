{ pkgs, ... }:

{
  time.timeZone = "Europe/Istanbul";
  i18n.defaultLocale = "en_US.UTF-8";
  console.keyMap = "trq";

  # Home-manager bozulsa da sistemi onarmaya yeten araclar.
  environment = {
    defaultPackages = [ ];
    systemPackages = with pkgs; [
      gitMinimal
      helix
    ];
    variables.EDITOR = "hx";
  };

  programs = {
    nano.enable = false;
    fish = {
      enable = true;
      generateCompletions = false;
    };
  };

  documentation = {
    doc.enable = false;
    info.enable = false;
    # fish modulu acar; rebuild'i yavaslatir, yalnizca apropos icin gereklidir.
    man.cache = {
      enable = false;
      generateAtRuntime = false;
    };
  };

  services.journald.settings.Journal = {
    Storage = "persistent";
    SystemMaxUse = "200M";
    SystemMaxFileSize = "25M";
    MaxRetentionSec = "2week";
  };
}
