# Ajanlarin sandbox'i. Ag ve nix yetkisi agentUsers'tan okunur; burada yalnizca daraltilir.
{
  config,
  lib,
  pkgs,
  jail-nix,
  ...
}:

let
  inherit (lib) mkOption types;

  jail = jail-nix.lib.init pkgs;
  policy = config.agentPolicy;
  inherit (config.environment) etc;
  caBundle = etc."ssl/certs/ca-certificates.crt".source;
  gpuDriver = config.systemd.tmpfiles.settings.graphics-driver."/run/opengl-driver"."L+".argument;

  # Butun kullanicilarda bulunur; tek kullaniciya gereken arac agents/<ad>.nix icine yazilir.
  commonTools = with pkgs; [
    bashInteractive
    coreutils
    curl
    diffutils
    fd
    file
    findutils
    gawk
    git
    gnugrep
    gnupatch
    gnused
    gnutar
    gzip
    jq
    less
    ripgrep
    tree
    which
  ];

  mkAgents =
    user: cfg:
    let
      home = config.users.users.${user}.home;
      limits = config.agentUsers.${user};

      common =
        with jail.combinators;
        [
          mount-cwd
          # setsid pencere boyutu degisimini bozar; TIOCSTI cekirdekte zaten kapali.
          no-new-session
          # User namespace, cekirdek aciklarina giden yaygin yoldur. Kendi sandbox'ini kuran araclar calismaz.
          (unsafe-add-raw-args "--disable-userns")
          (add-pkg-deps (commonTools ++ cfg.tools ++ [ pkgs.glibcLocales ]))
          (ro-bind "${pkgs.coreutils}/bin/env" "/usr/bin/env")
          (set-env "USER" user)
          (set-env "TMPDIR" "/tmp")
          (set-env "LOCALE_ARCHIVE" "${pkgs.glibcLocales}/lib/locale/locale-archive")
          (try-fwd-env "COLORTERM")
          # Kutuphanenin `network` ve `gpu` izinleri acilista nix-daemon ister; `work`te calismaz.
          (share-ns "net")
          time-zone
          (ro-bind "${etc.hosts.source}" "/etc/hosts")
          (ro-bind "${caBundle}" "/etc/ssl/certs/ca-certificates.crt")
          (ro-bind "${caBundle}" "/etc/ssl/certs/ca-bundle.crt")
        ]
        ++ (
          if limits.network == "providers" then
            [
              # DNS yok; adlari proxy cozer.
              (set-env "HTTPS_PROXY" config.agentProxy.url)
              (set-env "HTTP_PROXY" config.agentProxy.url)
              (set-env "NO_PROXY" "localhost,127.0.0.1")
            ]
          else
            [
              (ro-bind "${etc."nsswitch.conf".source}" "/etc/nsswitch.conf")
              (ro-bind "/etc/resolv.conf" "/etc/resolv.conf")
            ]
        )
        ++ lib.optionals cfg.gpu [
          (unsafe-add-raw-args "--dev-bind /dev/dri /dev/dri")
          (ro-bind "/sys/dev/char" "/sys/dev/char")
          (ro-bind "/sys/devices/pci0000:00" "/sys/devices/pci0000:00")
          (ro-bind "${gpuDriver}" "/run/opengl-driver")
          (state: state // { additionalRuntimeClosures = state.additionalRuntimeClosures ++ [ gpuDriver ]; })
        ]
        ++ lib.optionals limits.nix [
          (add-pkg-deps [ config.nix.package ])
          (ro-bind "/nix/store" "/nix/store")
          (ro-bind "/etc/nix" "/etc/nix")
          (ro-bind "/etc/static/nix" "/etc/static/nix")
          (rw-bind "/nix/var/nix/daemon-socket" "/nix/var/nix/daemon-socket")
          (set-env "NIX_REMOTE" "daemon")
          (rw-bind "${home}/.cache/nix" "${home}/.cache/nix")
        ];

      gitIdentity =
        name:
        jail.combinators.write-text "/etc/gitconfig" ''
          [user]
            name = ${name} (${user})
            email = ${name}@${user}.localhost
          [init]
            defaultBranch = main
        '';

      # Ajan /etc altindaki yonetici dosyasinin klasorunu degistiremez. Butun baglamalardan sonra gelmelidir.
      lockRoot = jail.combinators.add-runtime "RUNTIME_ARGS+=(--remount-ro /)";

      # `~` ve gizli klasorlerde baslamaz: ajanin kendi ayarlari proje olarak acilirdi.
      mkCommand =
        {
          name,
          package,
          permissions,
          stateDirs,
        }:
        pkgs.writeShellScriptBin name ''
          set -euo pipefail
          export HOME=${home}

          # mount-cwd gercek yolu baglasin diye sembolik bag cozulur.
          cwd="$(pwd -P)"
          if [[ "$cwd" != "$HOME"/* || "$cwd" == "$HOME"/.* ]]; then
            echo "${name}: run this in a project folder under ~" >&2
            exit 1
          fi
          cd "$cwd"

          ${lib.concatMapStrings (d: "mkdir -p \"$HOME/${d}\"\n") (
            stateDirs ++ lib.optional limits.nix ".cache/nix"
          )}
          exec ${
            lib.getExe (
              jail "${name}-${user}" package (common ++ [ (gitIdentity name) ] ++ permissions ++ [ lockRoot ])
            )
          } "$@"
        '';
    in
    {
      claude = mkCommand {
        name = "claude";
        package = pkgs.agentPackages.claude-code;
        permissions = with jail.combinators; [
          (ro-bind "${policy.claudeManaged { inherit (cfg) confirmSearch; }}" "/etc/claude-code/managed-settings.json")
          (rw-bind "${home}/.claude" "${home}/.claude")
          (set-env "CLAUDE_CONFIG_DIR" "${home}/.claude")
        ];
        stateDirs = [ ".claude" ];
      };

      agy = mkCommand {
        name = "agy";
        # Ayarlar sandbox icinde yazilir; disarida bir sembolik bag baska dosyaya yazdirabilirdi.
        package = pkgs.writeShellScriptBin "agy" ''
          set -euo pipefail
          cli="$HOME/.gemini/antigravity-cli"
          mkdir -p "$cli"
          [ -s "$cli/settings.json" ] || echo '{}' > "$cli/settings.json"
          jq --slurpfile base ${policy.agyBaseline} '. * $base[0]' "$cli/settings.json" > "$cli/settings.json.new"
          mv -f "$cli/settings.json.new" "$cli/settings.json"
          exec ${lib.getExe pkgs.agentPackages.antigravity-cli} "$@"
        '';
        permissions = with jail.combinators; [
          (ro-bind "${policy.agyAdmin}" "/etc/antigravity/admin_settings.json")
          (rw-bind "${home}/.gemini" "${home}/.gemini")
          (rw-bind "${home}/.antigravity" "${home}/.antigravity")
          (ro-bind "${policy.agyHooks}" "${home}/.gemini/config/hooks.json")
          (ro-bind "${policy.agyMcp}" "${home}/.gemini/config/mcp_config.json")
          (set-env "AGY_CLI_DISABLE_AUTO_UPDATE" "true")
        ];
        stateDirs = [
          ".gemini"
          ".antigravity"
        ];
      };
    };
in
{
  options = {
    agents = mkOption {
      default = { };
      description = "Users that can run agents.";
      type = types.attrsOf (
        types.submodule {
          options = {
            programs = mkOption {
              type = types.listOf (
                types.enum [
                  "claude"
                  "agy"
                ]
              );
              description = "Agents available to this user.";
            };
            tools = mkOption {
              type = types.listOf types.package;
              default = [ ];
              description = "Extra tools for this user.";
            };
            gpu = lib.mkEnableOption "GPU access";
            confirmSearch = lib.mkEnableOption "a prompt before every web search (Claude)";
          };
        }
      );
    };

    # claude.nix ve antigravity.nix doldurur.
    agentPolicy = {
      claudeManaged = mkOption { type = types.functionTo types.path; };
      agyAdmin = mkOption { type = types.path; };
      agyHooks = mkOption { type = types.path; };
      agyMcp = mkOption { type = types.path; };
      agyBaseline = mkOption { type = types.path; };
    };
  };

  config = {
    # Araclar kullanicinin kabugunda da bulunur.
    users.users = lib.mapAttrs (user: cfg: {
      packages = cfg.tools ++ lib.attrVals cfg.programs (mkAgents user cfg);
    }) config.agents;
  };
}
