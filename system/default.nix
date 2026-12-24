{
  imports = [
    ./hardware-configuration.nix
    ./hardware.nix
    ./boot.nix
    ./hardening.nix
    ./network.nix
    ./privileges.nix
    ./nix.nix
    ./desktop.nix
    ./base.nix

    ./users/dex.nix
    ./users/work.nix
    ./users/nixtest.nix
    ./users/projects.nix
    ./users/limits.nix
    ./users/proxy.nix
    ./users/prompt.nix

    ./agents/work.nix
    ./agents/nixtest.nix
    ./agents/projects.nix
    ./agents/jail.nix
    ./agents/claude.nix
    ./agents/antigravity.nix
  ];

  system.stateVersion = "26.11";
}
