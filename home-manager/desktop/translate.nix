{
  lib,
  pkgs,
  ...
}:

let
  wlPaste = lib.getExe' pkgs.wl-clipboard "wl-paste";
  notifySend = lib.getExe pkgs.libnotify;
  python = lib.getExe pkgs.python3;

  translateSelection = pkgs.writeTextFile {
    name = "translate-selection";
    executable = true;
    destination = "/bin/translate-selection";
    text = ''
      #!${python} -u
      import html
      import json
      import os
      import re
      import subprocess
      import sys
      import unicodedata
      import urllib.error
      import urllib.parse
      import urllib.request
      from pathlib import Path

      WL_PASTE = ${builtins.toJSON wlPaste}
      NOTIFY_SEND = ${builtins.toJSON notifySend}

      TEXT_MIMES = (
          "text/plain;charset=utf-8",
          "text/plain;charset=UTF-8",
          "text/plain",
          "UTF8_STRING",
          "TEXT",
          "STRING",
      )

      # Farsca/Urducaya ozgu harfler yoksa Arap alfabesi metinlerde sl=ar zorlanir;
      # kisa harekeli kelimelerin auto modunda Farsca/Urduca sanilmasi onlenir.
      ARABIC_RE = re.compile(r"[\u0600-\u06ff\u0750-\u077f\u08a0-\u08ff]")
      NON_ARABIC_EXT_RE = re.compile(
          r"[\u0679\u067e\u0686\u0688\u0691\u0698\u06a9\u06af\u06ba\u06be\u06c1\u06cc\u06d2]"
      )
      HARAKAT_RE = re.compile(r"[\u064b-\u065f\u0670]")


      def pid_file() -> Path:
          runtime = os.environ.get("XDG_RUNTIME_DIR") or "/tmp"
          return Path(runtime) / f"translate-selection-{os.getuid()}.pid"


      def claim_run() -> str:
          token = f"{os.getpid()}"
          try:
              pid_file().write_text(token, encoding="utf-8")
          except OSError:
              pass
          return token


      def is_latest_run(token: str) -> bool:
          try:
              return pid_file().read_text(encoding="utf-8").strip() == token
          except OSError:
              return True


      def notify(body: str) -> None:
          subprocess.run(
              [
                  NOTIFY_SEND,
                  "-a",
                  "translate",
                  "-h",
                  "string:x-canonical-private-synchronous:translate",
                  "Çeviri",
                  body,
              ],
              check=False,
              timeout=3,
          )


      def read_wayland_selection(primary: bool) -> str:
          base = [WL_PASTE]
          if primary:
              base.append("--primary")

          try:
              res = subprocess.run(
                  [*base, "--list-types"],
                  capture_output=True,
                  text=True,
                  timeout=1.5,
                  check=False,
              )
          except (OSError, subprocess.TimeoutExpired):
              return ""

          if res.returncode != 0 or not res.stdout.strip():
              return ""

          offered = {line.strip() for line in res.stdout.splitlines() if line.strip()}
          chosen = next((m for m in TEXT_MIMES if m in offered), None)
          if chosen is None:
              chosen = next((m for m in offered if m.startswith("text/plain")), None)
          if chosen is None:
              return ""

          try:
              pasted = subprocess.run(
                  [*base, "--no-newline", "--type", chosen],
                  capture_output=True,
                  timeout=2.0,
                  check=False,
              )
          except (OSError, subprocess.TimeoutExpired):
              return ""

          if pasted.returncode != 0:
              return ""

          return pasted.stdout.decode("utf-8", errors="replace")


      def state_file() -> Path:
          runtime = os.environ.get("XDG_RUNTIME_DIR") or "/tmp"
          return Path(runtime) / f"translate-selection-{os.getuid()}.json"


      def get_selected_text() -> str:
          primary = read_wayland_selection(primary=True)
          clipboard = read_wayland_selection(primary=False)

          prev_primary, prev_clipboard = "", ""
          sf = state_file()
          try:
              saved = json.loads(sf.read_text(encoding="utf-8"))
              prev_primary = saved.get("primary", "")
              prev_clipboard = saved.get("clipboard", "")
          except Exception:
              pass

          try:
              sf.write_text(
                  json.dumps({"primary": primary, "clipboard": clipboard}),
                  encoding="utf-8",
              )
          except OSError:
              pass

          # Okular'da "Metni Kopyala" panoyu guncelleyip primary'yi eski biraktiysa panoyu al.
          if clipboard.strip() and clipboard != prev_clipboard and primary == prev_primary:
              return clipboard
          if primary.strip():
              return primary
          return clipboard


      def normalize_text(raw: str) -> str:
          # PDF'lerdeki ayrik/orta hareke sunum formlari (U+FC5E..FC63, FCF2..FCF4, FE70..FE7F)
          # dogrudan NFKC yapilirsa kelime icine bosluk (U+0020) veya tatweel (U+0640) girer.
          # Once yalnizca birlestirici hareke kod noktalarina indirgenir.
          chars = []
          for ch in raw:
              cp = ord(ch)
              if (
                  (0xFC5E <= cp <= 0xFC63)
                  or (0xFCF2 <= cp <= 0xFCF4)
                  or (0xFE70 <= cp <= 0xFE7F)
              ):
                  decomp = unicodedata.normalize("NFKC", ch)
                  chars.append(
                      decomp[1:] if decomp and decomp[0] in (" ", "\u0640") else decomp
                  )
              else:
                  chars.append(ch)

          s = "".join(chars)

          # Sunum formlarini (ﻻ -> لا, ﷲ -> الله vb.) standart Arapca harflere cevirir
          # ve hareke birlesim sirasini (sedde + hareke) kanonik hale getirir.
          s = unicodedata.normalize("NFKC", s)

          # Tatweel/kashida (ـ), soft-hyphen ve gorunmez bidi kontrol karakterlerini temizler.
          s = re.sub(
              r"[\u00ad\u061c\u0640\u200b-\u200f\u202a-\u202e\u2066-\u2069\ufeff]",
              "",
              s,
          )

          # PDF cikaricisinin (Poppler/Okular) hareke onune koydugu yapay bosluklari kaldirir.
          s = re.sub(r"[ \t]+([\u064b-\u065f\u0670\u06d6-\u06ed]+)", r"\1", s)

          # Paragraf bosluklarini koruyup PDF satir sonu kirilmalarini tek boslukla birlestirir;
          # satir satir bolunmus eksik cumle cevirisini engeller.
          s = s.replace("\r\n", "\n").replace("\r", "\n")
          paragraphs = re.split(r"\n\s*\n+", s.strip())
          cleaned = []
          for para in paragraphs:
              para = re.sub(r"([A-Za-z])-\s*\n\s*([a-z])", r"\1\2", para)
              para = re.sub(r"\s+", " ", para).strip()
              if para:
                  cleaned.append(para)

          return "\n\n".join(cleaned)


      def detect_source_lang(text: str) -> str:
          if ARABIC_RE.search(text):
              if HARAKAT_RE.search(text) or not NON_ARABIC_EXT_RE.search(text):
                  return "ar"
          return "auto"


      def split_chunks(text: str, limit: int = 4200) -> list[str]:
          if len(text) <= limit:
              return [text]

          chunks = []
          current = ""
          for part in re.split(r"(\n\n|(?<=[.!?؟۔])\s+)", text):
              if not part:
                  continue
              if len(current) + len(part) <= limit:
                  current += part
              else:
                  if current.strip():
                      chunks.append(current.strip())
                  if len(part) <= limit:
                      current = part
                  else:
                      for i in range(0, len(part), limit):
                          piece = part[i : i + limit].strip()
                          if piece:
                              chunks.append(piece)
                      current = ""
          if current.strip():
              chunks.append(current.strip())
          return chunks or [text]


      def parse_mkewbc_payload(payload: object) -> str | None:
          if not isinstance(payload, list) or len(payload) <= 1:
              return None
          block = payload[1]
          if not isinstance(block, list) or not block or not isinstance(block[0], list):
              return None

          for variant in block[0]:
              if not isinstance(variant, list) or len(variant) <= 5:
                  continue
              segments = variant[5]
              if isinstance(segments, list) and segments:
                  parts: list[str] = []
                  for seg in segments:
                      if not isinstance(seg, list) or not seg or not isinstance(seg[0], str):
                          continue
                      piece = seg[0]
                      needs_space = len(seg) > 2 and bool(seg[2])
                      if (
                          parts
                          and needs_space
                          and not parts[-1].endswith((" ", "\n"))
                          and not piece.startswith((" ", "\n"))
                      ):
                          parts.append(" ")
                      parts.append(piece)
                  if parts:
                      return "".join(parts).strip()
              elif isinstance(variant[0], str) and variant[0].strip():
                  return variant[0].strip()
          return None


      def translate_web_rpc(text: str, sl: str, tl: str = "tr") -> str | None:
          inner = json.dumps([[text, sl, tl, True], [None]], ensure_ascii=False)
          outer = json.dumps([[["MkEWBc", inner, None, "generic"]]], ensure_ascii=False)
          body = urllib.parse.urlencode({"f.req": outer}).encode("utf-8")

          req = urllib.request.Request(
              "https://translate.google.com/_/TranslateWebserverUi/data/batchexecute"
              "?rpcids=MkEWBc&hl=tr&soc-app=1&soc-platform=1&soc-device=1&rt=c",
              data=body,
              headers={
                  "Content-Type": "application/x-www-form-urlencoded;charset=UTF-8",
                  "User-Agent": (
                      "Mozilla/5.0 (X11; Linux x86_64; rv:136.0) "
                      "Gecko/20100101 Firefox/136.0"
                  ),
              },
          )

          with urllib.request.urlopen(req, timeout=8) as resp:
              raw = resp.read().decode("utf-8", errors="replace")

          for line in raw.splitlines():
              stripped = line.strip()
              if not stripped.startswith("["):
                  continue
              try:
                  envelope = json.loads(stripped)
              except json.JSONDecodeError:
                  continue
              if not isinstance(envelope, list):
                  continue
              for item in envelope:
                  if (
                      isinstance(item, list)
                      and len(item) >= 3
                      and item[0] == "wrb.fr"
                      and item[1] == "MkEWBc"
                      and isinstance(item[2], str)
                  ):
                      payload = json.loads(item[2])
                      parsed = parse_mkewbc_payload(payload)
                      if parsed:
                          return parsed
          return None


      def translate_gtx_fallback(text: str, sl: str, tl: str = "tr") -> str | None:
          params = urllib.parse.urlencode(
              {"client": "gtx", "sl": sl, "tl": tl, "dt": "t", "q": text}
          )
          req = urllib.request.Request(
              f"https://translate.googleapis.com/translate_a/single?{params}",
              headers={
                  "User-Agent": (
                      "Mozilla/5.0 (X11; Linux x86_64; rv:136.0) "
                      "Gecko/20100101 Firefox/136.0"
                  ),
              },
          )
          with urllib.request.urlopen(req, timeout=8) as resp:
              data = json.loads(resp.read().decode("utf-8", errors="replace"))

          if isinstance(data, list) and data and isinstance(data[0], list):
              parts = [
                  seg[0]
                  for seg in data[0]
                  if isinstance(seg, list) and seg and isinstance(seg[0], str)
              ]
              if parts:
                  return "".join(parts).strip()
          return None


      def translate_chunk(text: str, sl: str) -> str:
          try:
              result = translate_web_rpc(text, sl)
              if result:
                  return result
          except Exception:
              pass

          result = translate_gtx_fallback(text, sl)
          if result:
              return result
          raise RuntimeError("Çeviri yanıtı alınamadı.")


      def main() -> int:
          token = claim_run()

          raw = get_selected_text()
          cleaned = normalize_text(raw)
          if not cleaned:
              if is_latest_run(token):
                  notify(html.escape("Seçili metin bulunamadı."))
              return 0

          sl = detect_source_lang(cleaned)

          try:
              translated_parts = [translate_chunk(ch, sl) for ch in split_chunks(cleaned)]
              final_text = "\n\n".join(p for p in translated_parts if p)
          except urllib.error.URLError:
              if is_latest_run(token):
                  notify(html.escape("Bağlantı hatası: Google Translate'e ulaşılamadı."))
              return 1
          except Exception as exc:
              if is_latest_run(token):
                  notify(html.escape(f"Çeviri hatası: {exc}"))
              return 1

          if is_latest_run(token) and final_text:
              orig_size = "115%" if sl == "ar" else "100%"
              orig_markup = (
                  f'<span foreground="#4b525a" size="{orig_size}">'
                  f"{html.escape(cleaned)}</span>"
              )
              tr_markup = (
                  f'<span foreground="#121417" weight="600">'
                  f"{html.escape(final_text)}</span>"
              )
              notify(f"{orig_markup}\n\n{tr_markup}")
          return 0


      if __name__ == "__main__":
          sys.exit(main())
    '';
    checkPhase = ''
      ${python} -m py_compile "$target"
    '';
  };
in
{
  home.packages = [ translateSelection ];

  services.mako.settings."app-name=translate" = {
    anchor = "top-center";
    layer = "overlay";
    font = "Inter 14";
    width = 660;
    height = 700;
    margin = 14;
    padding = "16,22";
    background-color = "#f6f5f0";
    text-color = "#121417";
    border-color = "#c9cdd2";
    border-size = 2;
    border-radius = 8;
    default-timeout = 0;
    ignore-timeout = 1;
    history = 0;
    markup = 1;
    format = "%b";
    on-button-left = "dismiss --no-history";
    on-button-middle = "dismiss --no-history";
    on-button-right = "dismiss --no-history";
  };
}
