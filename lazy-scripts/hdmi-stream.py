#!/usr/bin/env nix-shell
#! nix-shell -i python3 -p python3 ffmpeg xdg-utils
"""Serves the HDMI capture card (Cam Link 4K) as a live MJPEG webpage.

Runs one ffmpeg capture process and fans its frames out to any number of
browser tabs connected to /stream, restarting ffmpeg if it dies (the card
is prone to dropping its USB connection under load).
"""
import argparse
import glob
import http.server
import os
import socket
import subprocess
import sys
import threading
import time

CARD_NAME = "Cam Link 4K"
BOUNDARY = b"camerastreamframe"

PAGE = """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>Cam Link 4K - Live</title>
<style>
  :root { color-scheme: dark; }
  * { box-sizing: border-box; }
  body {
    margin: 0;
    min-height: 100vh;
    display: flex;
    flex-direction: column;
    background: #0b0c0f;
    color: #e6e6e6;
    font-family: system-ui, sans-serif;
  }
  header {
    padding: 0.75rem 1.25rem;
    display: flex;
    align-items: center;
    justify-content: space-between;
    border-bottom: 1px solid #1f2126;
  }
  header h1 { font-size: 1rem; font-weight: 600; margin: 0; }
  #status { font-size: 0.85rem; color: #8a8f98; }
  #status.live { color: #4ade80; }
  #status.down { color: #f87171; }
  main {
    flex: 1;
    display: flex;
    align-items: center;
    justify-content: center;
    overflow: hidden;
  }
  img { max-width: 100%; max-height: 100%; object-fit: contain; }
</style>
</head>
<body>
<header>
  <h1>Cam Link 4K</h1>
  <span id="status">connecting&hellip;</span>
</header>
<main>
  <img id="feed" src="/stream" alt="HDMI capture feed">
</main>
<script>
  var img = document.getElementById('feed');
  var status = document.getElementById('status');
  img.addEventListener('load', function () {
    status.textContent = 'live';
    status.className = 'live';
  });
  img.addEventListener('error', function () {
    status.textContent = 'reconnecting…';
    status.className = 'down';
    setTimeout(function () {
      img.src = '/stream?t=' + Date.now();
    }, 2000);
  });
</script>
</body>
</html>
"""


def find_video_device():
    device = None
    for path in sorted(glob.glob("/sys/class/video4linux/video*")):
        try:
            with open(os.path.join(path, "name")) as f:
                name = f.read().strip()
            with open(os.path.join(path, "index")) as f:
                index = f.read().strip()
        except OSError:
            continue
        if CARD_NAME in name and index == "0":
            # Highest-numbered match wins: a stale ghost node left behind by
            # a dropped USB connection sorts first but no longer streams.
            device = "/dev/" + os.path.basename(path)
    return device


def local_ip():
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(("8.8.8.8", 80))
        return s.getsockname()[0]
    finally:
        s.close()


def open_browser(url):
    cmd = ["xdg-open", url]
    if os.geteuid() == 0 and os.environ.get("SUDO_USER"):
        # Run as root (e.g. under sudo) has no DISPLAY/XDG_RUNTIME_DIR for
        # the logged-in session, so xdg-open can't reach the real browser -
        # reconstruct that environment and run it as the invoking user.
        user = os.environ["SUDO_USER"]
        runtime_dir = "/run/user/{}".format(os.environ.get("SUDO_UID", ""))
        env_assignments = ["DISPLAY=:0", "XDG_RUNTIME_DIR=" + runtime_dir,
                            "DBUS_SESSION_BUS_ADDRESS=unix:path=" + runtime_dir + "/bus"]
        if os.path.isdir(runtime_dir):
            for name in os.listdir(runtime_dir):
                if name.startswith("wayland-") and not name.endswith(".lock"):
                    env_assignments.append("WAYLAND_DISPLAY=" + name)
                    break
        cmd = ["sudo", "-u", user, "env"] + env_assignments + cmd
    try:
        subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except OSError:
        pass


class Broadcaster:
    def __init__(self):
        self.clients = []
        self.lock = threading.Lock()
        threading.Thread(target=self._run, daemon=True).start()

    def _run(self):
        while True:
            device = find_video_device()
            if device is None:
                time.sleep(1)
                continue
            proc = subprocess.Popen(
                [
                    "ffmpeg", "-hide_banner", "-loglevel", "error",
                    "-f", "v4l2", "-input_format", "yuyv422",
                    "-video_size", "1920x1080", "-i", device,
                    "-c:v", "mjpeg", "-q:v", "5",
                    "-f", "mjpeg", "-",
                ],
                stdout=subprocess.PIPE,
            )
            self._pump(proc)
            proc.wait()
            self._drop_clients()
            time.sleep(1)

    def _pump(self, proc):
        buf = b""
        while True:
            chunk = proc.stdout.read(65536)
            if not chunk:
                return
            buf += chunk
            while True:
                start = buf.find(b"\xff\xd8")
                if start == -1:
                    break
                end = buf.find(b"\xff\xd8", start + 2)
                if end == -1:
                    break
                self._broadcast(buf[start:end])
                buf = buf[end:]

    def _broadcast(self, frame):
        part = (
            b"--" + BOUNDARY + b"\r\n"
            b"Content-Type: image/jpeg\r\n"
            b"Content-Length: " + str(len(frame)).encode() + b"\r\n\r\n"
            + frame + b"\r\n"
        )
        with self.lock:
            clients = list(self.clients)
        for client in clients:
            try:
                client.wfile.write(part)
                client.wfile.flush()
            except OSError:
                self.unregister(client)

    def _drop_clients(self):
        with self.lock:
            clients = list(self.clients)
        for client in clients:
            try:
                client.connection.shutdown(socket.SHUT_RDWR)
            except OSError:
                pass

    def register(self, handler):
        with self.lock:
            self.clients.append(handler)

    def unregister(self, handler):
        with self.lock:
            if handler in self.clients:
                self.clients.remove(handler)


def make_handler(broadcaster):
    class Handler(http.server.BaseHTTPRequestHandler):
        def log_message(self, fmt, *args):
            pass

        def do_GET(self):
            if self.path.startswith("/stream"):
                self.send_response(200)
                self.send_header(
                    "Content-Type",
                    "multipart/x-mixed-replace; boundary=" + BOUNDARY.decode(),
                )
                self.end_headers()
                broadcaster.register(self)
                self.connection.settimeout(5)
                try:
                    while True:
                        try:
                            if self.connection.recv(1024) == b"":
                                break
                        except socket.timeout:
                            continue
                except OSError:
                    pass
                finally:
                    broadcaster.unregister(self)
            else:
                body = PAGE.encode()
                self.send_response(200)
                self.send_header("Content-Type", "text/html; charset=utf-8")
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)

    return Handler


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("-p", "--port", type=int, default=8080)
    args = parser.parse_args()

    broadcaster = Broadcaster()
    server = http.server.ThreadingHTTPServer(("0.0.0.0", args.port), make_handler(broadcaster))

    url = "http://{}:{}/".format(local_ip(), args.port)
    print("Starting HDMI stream webpage on port {}.".format(args.port))
    print("Open in a browser: {}".format(url))
    print("Press Ctrl+C to stop.")

    open_browser(url)

    try:
        server.serve_forever()
    except KeyboardInterrupt:
        sys.exit(0)


if __name__ == "__main__":
    main()
