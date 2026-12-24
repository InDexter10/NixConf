{ pkgs, ... }:

{
  agents.work = {
    programs = [ "claude" ];
    confirmSearch = true; # arama metni hassas bilgi icerebilir
    tools = with pkgs; [
      poppler-utils # PDF
      (tesseract.override {
        enableLanguages = [
          "tur"
          "eng"
        ];
      }) # OCR
      # UDF, icinde XML olan bir ZIP'tir.
      unzip
      zip
      libxml2
    ];
  };

  # Claude kapaliyken de sohbet ve okunan dosya kayitlari 48 saatte silinir; giris ve ayarlar kalir.
  systemd.tmpfiles.rules = [
    "e /home/work/.claude - - - mM:2d"
    "x /home/work/.claude/.credentials.json"
    "x /home/work/.claude/.claude.json"
    "x /home/work/.claude/settings.json"
  ];
  # Varsayilan gunde birdir; 48 saat 72 saate uzardi.
  systemd.timers.systemd-tmpfiles-clean.timerConfig.OnUnitActiveSec = "1h";
}
