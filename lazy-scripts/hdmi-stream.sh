#!/usr/bin/env nix-shell
#! nix-shell -i bash -p ffmpeg iproute2
set -euo pipefail

# Streams the HDMI capture card over the network as MJPEG so it can be
# opened directly in any web browser (no audio - MJPEG can't carry it).
#
# Detected on this laptop: Cam Link 4K, yuyv422, 1920x1080

card_name="Cam Link 4K"
port="8080"

video_device=""
for dev in /sys/class/video4linux/video*; do
  name=$(cat "$dev/name" 2>/dev/null)
  index=$(cat "$dev/index" 2>/dev/null)
  if [[ "$name" == *"$card_name"* ]] && [ "$index" = "0" ]; then
    # Keep the highest-numbered match: a stale ghost node left behind by a
    # dropped USB connection sorts first but no longer actually streams.
    video_device="/dev/$(basename "$dev")"
  fi
done

if [ -z "$video_device" ]; then
  echo "Could not find a \"$card_name\" video capture device. Is it plugged in?" >&2
  exit 1
fi

while [ $# -gt 0 ]; do
  case "$1" in
    -p|--port)
      port="$2"
      shift 2
      ;;
    *)
      echo "Usage: hdmi-stream.sh [-p PORT]" >&2
      exit 1
      ;;
  esac
done

ip=$(ip -4 -o addr show scope global | awk '{print $4}' | cut -d/ -f1 | head -n1)

# Chrome/Firefox won't render a multipart/x-mixed-replace stream when you
# navigate straight to it, only when it's loaded as a subresource - so wrap
# it in a page with an <img> tag instead of opening the raw stream URL.
viewer="/tmp/hdmi-stream-viewer.html"
cat > "$viewer" <<HTML
<!doctype html>
<html>
<body style="margin:0;background:#000">
<img src="http://$ip:$port/" style="width:100vw;height:100vh;object-fit:contain">
</body>
</html>
HTML

echo "Starting HDMI stream on port $port."
echo "Viewer page: $viewer"
echo "Press Ctrl+C to stop."

if command -v xdg-open >/dev/null 2>&1; then
  xdg-open "$viewer" >/dev/null 2>&1 &
fi

exec ffmpeg -hide_banner \
  -f v4l2 -input_format yuyv422 -video_size 1920x1080 -i "$video_device" \
  -c:v mjpeg -q:v 5 \
  -f mpjpeg -listen 1 "http://0.0.0.0:$port"
