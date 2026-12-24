{
  nix = {
    channel.enable = false;

    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      allowed-users = [
        "root"
        "dex"
      ];
      warn-dirty = false;

      # Bos alan 10 GiB altina inince 25 GiB olana kadar temizler.
      min-free = 10 * 1024 * 1024 * 1024;
      max-free = 25 * 1024 * 1024 * 1024;
    };

    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 7d";
    };

    # gc ile cakismaz (Pazartesi 00:00).
    optimise = {
      automatic = true;
      dates = [ "Sun 03:30" ];
    };

    # Build'ler masaustunu yavaslatmasin.
    daemonCPUSchedPolicy = "batch";
    daemonIOSchedClass = "idle";
  };

  systemd.services.nix-daemon.serviceConfig.MemoryHigh = "80%";
}
