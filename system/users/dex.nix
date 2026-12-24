# Yonetici; ajan kullanicilarinin kabuguna ve dosyalarina yalnizca o ulasir.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  # Ajan kullanicisinin evini dex'in dosyalariymis gibi gosterir; dex'in yazdiklari o kullaniciya ait olur.
  mkView =
    name: u:
    lib.nameValuePair "/home/dex/${u.folder}" {
      device = "/home/${name}";
      fsType = "none";
      options = [
        "bind"
        # b:<diskteki uid>:<gorunen uid>:<adet>
        "X-mount.idmap=b:${toString u.uid}:1000:1"
        "nosuid"
        "nodev"
        "noexec"
        "nosymfollow" # sembolik bag dex'i baska dosyaya yonlendiremez
        "nofail"
      ];
    };
in
{
  users.groups.dex.gid = 1000;

  users.users.dex = {
    isNormalUser = true;
    uid = 1000;
    group = "dex";
    description = "Main administrator user";
    homeMode = "0700";
    extraGroups = [
      "networkmanager"
      "wheel"
    ];
    shell = pkgs.fish;
  };

  # tty1 girisi dogrudan masaustunu acar.
  programs.fish.loginShellInit = ''
    if test "$USER" = dex; and test -z "$WAYLAND_DISPLAY"; and test (tty) = /dev/tty1
        exec labwc
    end
  '';

  # ww, nn, pp parola sormaz. run0 hedef kullaniciyi polkit'e bildirmedigi icin machinectl kullanilir.
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (action.id == "org.freedesktop.machine1.host-shell" &&
          subject.user == "dex" && subject.local && subject.active &&
          ${builtins.toJSON (lib.attrNames config.agentUsers)}.indexOf(action.lookup("user")) >= 0) {
        return polkit.Result.YES;
      }
      return polkit.Result.NOT_HANDLED;
    });
  '';

  fileSystems = lib.mapAttrs' mkView config.agentUsers;
}
