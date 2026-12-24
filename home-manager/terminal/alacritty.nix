{
  programs.alacritty = {
    enable = true;

    settings = {
      # ww, nn, pp pencerelerindeki programlar panoya erisemez.
      terminal.osc52 = "Disabled";

      window.padding = {
        x = 8;
        y = 8;
      };

      font = {
        normal.family = "JetBrains Mono";
        size = 11;
      };

      scrolling = {
        history = 5000;
        multiplier = 5;
      };

      # Secilen metin hem orta tusla hem Ctrl+Shift+V ile yapistirilir.
      selection.save_to_clipboard = true;

      cursor.style.blinking = "On";
      mouse.hide_when_typing = true;

      bell = {
        duration = 100;
        color = "#31353c";
      };

      keyboard.bindings = [
        {
          key = "Enter";
          mods = "Control|Shift";
          action = "SpawnNewInstance";
        }
      ];

      # helix hex_steel_custom paleti, Claude Code dark-ansi rollerine gore.
      # Kod: bright magenta keyword, bright cyan type, bright blue literal, bright green string,
      # bright yellow fonksiyon, bright black yorum, normal white diger. normal red/green diff
      # arka plani.
      colors = {
        primary = {
          background = "#141513";
          foreground = "#76797a";
        };

        normal = {
          black = "#0e0e0d";
          red = "#591600";
          green = "#464a00";
          yellow = "#f69c3c";
          blue = "#396884";
          magenta = "#f23672";
          cyan = "#6e8789";
          white = "#6d6666";
        };

        bright = {
          black = "#31353c";
          red = "#ff4000";
          green = "#6e8789";
          yellow = "#c3c3bd";
          blue = "#f78c5e";
          magenta = "#6e8789";
          cyan = "#9bc1bb";
          white = "#76797a";
        };

        selection = {
          text = "#080a0b";
          background = "#4a9aa6";
        };

        cursor = {
          text = "#0e0e0d";
          cursor = "#d4d987";
        };
      };
    };
  };
}
