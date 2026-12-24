{ lib, ... }:

{
  networking = {
    hostName = "msi";
    enableIPv6 = false;

    nameservers = [
      "9.9.9.9#dns.quad9.net"
      "149.112.112.112#dns.quad9.net"
    ];

    nftables.enable = true;
    firewall = {
      enable = true;
      allowPing = false;
      checkReversePath = "strict";
      filterForward = true;
    };

    modemmanager.enable = false;
    networkmanager = {
      enable = true;

      # Agin dagittigi DNS sunuculari kullanilmaz; tum sorgular resolved uzerinden Quad9'a gider.
      dns = lib.mkForce "none";
      settings.main.systemd-resolved = false;

      wifi = {
        powersave = false;
        macAddress = "stable";
      };
      ethernet.macAddress = "stable";
      connectionConfig."ipv4.dhcp-send-hostname" = false;
      unmanaged = [ "type:wifi-p2p" ];
    };
  };

  services = {
    resolved = {
      enable = true;
      settings.Resolve = {
        DNSOverTLS = true;
        # Dogrulamayi Quad9 yapar.
        DNSSEC = false;
        Domains = [ "~." ];
        FallbackDNS = [ ];
        LLMNR = false;
        MulticastDNS = false;
      };
    };

    chrony = {
      enable = true;
      enableNTS = true;
      servers = [
        "time.cloudflare.com"
        "nts.netnod.se"
        "ptbtime1.ptb.de"
      ];
      extraFlags = [ "-4" ];
    };
  };

  boot = {
    extraModprobeConfig = "options iwlmvm power_scheme=1";

    kernelParams = [ "ipv6.disable=1" ];

    kernel.sysctl = {
      # ipv6.disable=1 iken bu anahtarlar cekirdekte yoktur.
      "net.ipv6.conf.all.disable_ipv6" = lib.mkForce null;
      "net.ipv6.conf.default.disable_ipv6" = lib.mkForce null;
      "net.ipv6.conf.default.use_tempaddr" = lib.mkForce null;

      "net.ipv4.tcp_rfc1337" = 1;

      "net.ipv4.conf.all.accept_redirects" = 0;
      "net.ipv4.conf.default.accept_redirects" = 0;
      "net.ipv4.conf.all.secure_redirects" = 0;
      "net.ipv4.conf.default.secure_redirects" = 0;
      "net.ipv4.conf.all.send_redirects" = 0;
      "net.ipv4.conf.default.send_redirects" = 0;

      "net.ipv4.conf.all.accept_source_route" = 0;
      "net.ipv4.conf.default.accept_source_route" = 0;

      "net.ipv4.conf.all.arp_ignore" = 1;
      "net.ipv4.conf.default.arp_ignore" = 1;
      "net.ipv4.conf.all.arp_announce" = 2;
      "net.ipv4.conf.default.arp_announce" = 2;
    };
  };
}
