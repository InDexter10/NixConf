# Claude'un yonetici ayarlari; kullanici ve proje ayarlari gevsetemez. Guvenlik siniri degildir.
{ lib, pkgs, ... }:

{
  agentPolicy.claudeManaged =
    { confirmSearch }:
    (pkgs.formats.json { }).generate "claude-managed-settings.json" {
      env = {
        CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC = "1";
        # Ustteki ayar bunu kapsamaz.
        CLAUDE_CODE_DISABLE_OFFICIAL_MARKETPLACE_AUTOINSTALL = "1";
        CLAUDE_CODE_DISABLE_CRON = "1";
      };

      # Suresi dolan sohbetler Claude'un sonraki acilisinda silinir.
      cleanupPeriodDays = 2;
      autoMemoryEnabled = false;

      attribution = {
        commit = "";
        pr = "";
        sessionUrl = false;
      };

      # Eklenti yuzeyi: hepsi kapali.
      disableAllHooks = true;
      allowManagedMcpServersOnly = true;
      allowedMcpServers = [ ];
      disableClaudeAiConnectors = true;
      strictKnownMarketplaces = [ ];
      disableSideloadFlags = true;
      disableRemoteControl = true;
      disableArtifact = true;

      permissions = {
        disableBypassPermissionsMode = "disable";
        blockWritesOutsideWorkingDirectories = true;

        deny = [
          "WebFetch" # adresi ajan secer: veri sizdirma yolu
          "Read(~/.claude/.credentials.json)"
        ];
        # Auto modda da sorulur.
        ask = [
          "Bash(curl *)"
          "Bash(git clean*)"
          "Bash(git reset --hard*)"
          "Bash(rm *)"
        ]
        ++ lib.optional confirmSearch "WebSearch";
        allow = lib.optional (!confirmSearch) "WebSearch";
      };
    };
}
