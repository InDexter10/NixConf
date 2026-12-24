# agy (Antigravity CLI) ayarlari. Guvenlik siniri degildir.
# Telemetri dosyadan kapanmaz: agy icinde /config > Enable Telemetry.
{ pkgs, ... }:

let
  json = name: (pkgs.formats.json { }).generate "antigravity-${name}.json";
in
{
  agentPolicy = {
    # Kullanici gevsetemez. Tek gecersiz deger butun dosyayi etkisiz kilar.
    agyAdmin = json "admin" {
      agentControls.permissionPreset = "request_review";

      # Eklenti yuzeyi: hepsi kapali.
      browserControls.browserEnabled = false;
      mcpControls.mcpEnabled = false;
      pluginControls = {
        pluginsDisabled = true;
        marketplaceDisabled = true;
      };
      featureControls = {
        remoteControlEnabled = false;
        remoteAgentsEnabled = false;
      };
    };

    # Yalnizca kullanici duzeyi; projedeki .agents/hooks.json yine yuklenir.
    agyHooks = json "hooks" { };
    agyMcp = json "mcp" { mcpServers = { }; };

    # Her acilista settings.json uzerine yazilir. agy'nin config/ altinda tuttugu izinleri kapsamaz.
    agyBaseline = json "settings" {
      toolPermission = "request-review";
      allowNonWorkspaceAccess = false;
      showFeedbackSurvey = false;
      useG1Credits = false; # kota bitince ucretli krediye gecmez

      permissions = {
        allow = [ ];
        deny = [
          "read_url(*)" # adresi ajan secer: veri sizdirma yolu
          "execute_url(*)"
          "mcp(*)"
        ];
        ask = [
          "command(curl)"
          "command(git clean)"
          "command(git reset --hard)"
          "command(rm)"
        ];
      };
    };
  };
}
