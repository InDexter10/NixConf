{
  security = {
    protectKernelImage = true;
    lockKernelModules = true;
  };

  boot = {
    kexec.enable = false;

    # lockKernelModules acilistan sonra modul yuklemeyi kapatir; sonradan gerekenler burada yuklenir.
    kernelModules = [
      # USB bellek (NixOS ISO'su yazmak icin)
      "usb_storage"
      "uas"
      "sd_mod"

      "fuse"
      "af_packet"

      # Wi-Fi sifreleri: CCMP, GCMP, PMF/WPA3
      "aes"
      "ctr"
      "ccm"
      "gcm"
      "cmac"
    ];

    blacklistedKernelModules = [
      "bluetooth"
      "btusb"
      "kvm"
      "kvm-intel"
    ];

    kernelParams = [
      "slab_nomerge"
      "page_alloc.shuffle=1"

      "vsyscall=none"
      "debugfs=off"

      # 32-bit uygulamalar (Steam, Wine) calismaz.
      "ia32_emulation=0"
    ];

    kernel.sysctl = {
      "kernel.kptr_restrict" = 2;
      "kernel.dmesg_restrict" = 1;
      "kernel.sysrq" = 0;
      "kernel.yama.ptrace_scope" = 2;

      "kernel.unprivileged_bpf_disabled" = 1;
      "net.core.bpf_jit_harden" = 2;
      "kernel.io_uring_disabled" = 2;

      # Sifir olamaz: Flatpak, bubblewrap ve Nix sandbox'i user namespace kullanir.
      "user.max_user_namespaces" = 500;

      "fs.protected_fifos" = 2;
      "fs.protected_regular" = 2;

      "dev.tty.ldisc_autoload" = 0;
      # Terminale tus enjeksiyonunu engeller; agents/jail.nix (no-new-session) buna dayanir.
      "dev.tty.legacy_tiocsti" = 0;
    };
  };

  systemd = {
    coredump.enable = false;
    settings.Manager.DefaultLimitCORE = "0:0";
  };
}
