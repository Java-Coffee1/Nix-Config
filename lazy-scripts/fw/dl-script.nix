{ pkgs, ... }:

{
  # Downloads a song/playlist with yt-dlp, then tags each file with BPM and
  # musical key (for DJing) — nothing upstream does that tagging step, so
  # it's stitched together here from bpm-tools/keyfinder-cli + mutagen.
  environment.systemPackages = [
    (pkgs.writeShellApplication {
      name = "dl";
      runtimeInputs = [
        pkgs.yt-dlp
        pkgs.ffmpeg
        pkgs.bpm-tools
        pkgs.keyfinder-cli
        pkgs.atomicparsley # yt-dlp prefers this over its ffmpeg fallback for embedding cover art into m4a
        (pkgs.python3.withPackages (p: [ p.mutagen ]))
      ];
      text = ''
        url="$1"
        [ -n "$url" ] || { echo "usage: dl <song or playlist url>"; exit 1; }

        # --convert-thumbnails jpg: YouTube serves webp thumbnails, which some
        # embedders/taggers (incl. older Mixxx builds) fail to read as cover art.
        yt-dlp -x --embed-metadata --embed-thumbnail --convert-thumbnails jpg --no-playlist \
          -o "%(playlist_title&{}/|)s%(playlist_index&{} - |)s%(title)s.%(ext)s" \
          --print after_move:filepath "$url" |
        while read -r f; do
          [ -f "$f" ] || continue

          bpm=$(ffmpeg -nostdin -v error -i "$f" -vn -ac 1 -ar 44100 -f f32le - | bpm -f "%.0f")
          key=$(keyfinder-cli "$f" < /dev/null)
          [ -n "$bpm" ] && [ -n "$key" ] || { echo "skipped: $f"; continue; }

          # TKEY (mp3) and the "----:com.apple.iTunes:initialkey" freeform atom
          # (m4a) are the exact frames Mixxx itself reads/writes for musical key,
          # so files land pre-tagged and Mixxx skips its own key/BPM analysis.
          python3 -c '
        import sys, mutagen
        from mutagen.easyid3 import EasyID3
        from mutagen.easymp4 import EasyMP4Tags

        EasyID3.RegisterTextKey("initialkey", "TKEY")
        EasyMP4Tags.RegisterFreeformKey("initialkey", "initialkey")

        song = mutagen.File(sys.argv[1], easy=True)
        song["bpm"] = sys.argv[2]
        song["initialkey"] = sys.argv[3]
        song.save()
        ' "$f" "$bpm" "$key" && echo "$bpm BPM, $key: $f"
        done
      '';
    })
  ];
}
