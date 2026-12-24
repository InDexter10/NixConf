# Ajan kullanicilarinin sistem duzeyindeki sinirlari. Jail asilsa da gecerlidir; bu yuzden agents/ okunmaz.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib) mkOption types;

  users = config.agentUsers;
  names = lib.attrNames users;

  jumpFor =
    network: chain:
    let
      uids = map (u: toString u.uid) (lib.filter (u: u.network == network) (lib.attrValues users));
    in
    lib.optionalString (uids != [ ]) "meta skuid { ${lib.concatStringsSep ", " uids} } jump ${chain}";
in
{
  options.agentUsers = mkOption {
    default = { };
    description = "Users that run agents, with system-level limits.";
    type = types.attrsOf (
      types.submodule {
        options = {
          uid = mkOption {
            type = types.int;
            description = "Fixed uid, also used as gid.";
          };
          folder = mkOption {
            type = types.str;
            description = "Folder under /home/dex that shows this home.";
          };
          color = mkOption {
            type = types.enum [
              "red"
              "green"
              "blue"
              "magenta"
              "cyan"
              "yellow"
            ];
            description = "Prompt label color.";
          };
          network = mkOption {
            type = types.enum [
              "providers"
              "https"
            ];
            default = "providers";
            description = ''
              providers: only the hosts in proxy.nix.
              https: the whole internet, port 443 only.
            '';
          };
          nix = lib.mkEnableOption "nix-daemon access";
        };
      }
    );
  };

  config = {
    users.groups = lib.mapAttrs (_: u: { gid = u.uid; }) users;
    users.users = lib.mapAttrs (name: u: {
      isNormalUser = true;
      inherit (u) uid;
      group = name;
      shell = pkgs.fish;
    }) users;

    nix.settings.allowed-users = lib.attrNames (lib.filterAttrs (_: u: u.nix) users);

    # Ayricalikli islem isteyemezler.
    security.polkit.extraConfig = ''
      polkit.addRule(function(action, subject) {
        if (${builtins.toJSON names}.indexOf(subject.user) >= 0) {
          return polkit.Result.NO;
        }
        return polkit.Result.NOT_HANDLED;
      });
    '';

    # Oturum kapaninca arka plandaki surecler de kapanir.
    services.logind.settings.Login.KillOnlyUsers = lib.concatStringsSep " " names;

    # Masaustu ve sistem onceliklidir.
    systemd.slices = lib.mapAttrs' (
      _: u:
      lib.nameValuePair "user-${toString u.uid}" {
        overrideStrategy = "asDropin";
        sliceConfig = {
          MemoryHigh = "85%";
          MemoryMax = "90%";
          TasksMax = 4096;
          CPUWeight = 50;
        };
      }
    ) users;

    # nixbld de sinirlanir; yoksa ag siniri bir derlemeyle asilir.
    networking.nftables.tables.agent-egress = {
      family = "inet";
      content = ''
        chain output {
          type filter hook output priority filter; policy accept;
          ${jumpFor "providers" "proxied"}
          ${jumpFor "https" "direct"}
          meta skuid ${toString config.users.users.tinyproxy.uid} jump direct
          meta skgid ${toString config.ids.gids.nixbld} jump builders
        }

        # Diger yerel portlar kapali: baska kullanicinin sureci internete kopru olabilir.
        chain proxied {
          ip daddr 127.0.0.1 tcp dport ${toString config.agentProxy.port} accept
          counter reject
        }

        chain direct {
          ip daddr 127.0.0.53 accept
          oifname "lo" jump local
          jump internet
        }

        chain builders {
          ip daddr 127.0.0.53 accept
          oifname "lo" counter reject
          jump internet
        }

        # 8000-8999: web onizleme. 32768-60999: agy'nin kendi ic baglantilari.
        chain local {
          ct state established,related accept
          tcp dport { 8000-8999, 32768-60999 } accept
          counter reject
        }

        chain internet {
          ip daddr {
            0.0.0.0/8,
            10.0.0.0/8,
            100.64.0.0/10,
            169.254.0.0/16,
            172.16.0.0/12,
            192.0.0.0/24,
            192.168.0.0/16,
            198.18.0.0/15,
            224.0.0.0/4,
            240.0.0.0/4
          } counter reject
          meta nfproto ipv4 tcp dport 443 accept
          counter reject
        }
      '';
    };
  };
}
