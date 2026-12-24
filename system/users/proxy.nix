# `network = "providers"` olan kullanicilarin tek cikisi.
# Reddedilen adresler: journalctl -u tinyproxy | grep refused
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.agentProxy;

  # Tam ad yazilir: *.googleapis.com gibi kaliplar baskasinin depolama alanina da yol acar.
  hosts = [
    "api.anthropic.com"
    "claude.ai"
    "claude.com"
    "platform.claude.com"
  ];
in
{
  options.agentProxy = {
    port = lib.mkOption {
      type = lib.types.port;
      default = 3128;
      readOnly = true;
    };
    url = lib.mkOption {
      type = lib.types.str;
      default = "http://127.0.0.1:${toString cfg.port}";
      readOnly = true;
    };
  };

  config = {
    services.tinyproxy = {
      enable = true;
      settings = {
        Port = cfg.port;
        Listen = "127.0.0.1";
        Allow = "127.0.0.1";
        ConnectPort = 443;
        Filter = pkgs.writeText "agent-hosts" (lib.concatLines hosts);
        FilterType = "fnmatch";
        FilterDefaultDeny = true;
        # Gidilen adresler loglanmaz, yalnizca reddedilenler.
        LogLevel = "Notice";
      };
    };

    # limits.nix'teki guvenlik duvari kurali sabit uid ister.
    users.users.tinyproxy.uid = 399;
  };
}
