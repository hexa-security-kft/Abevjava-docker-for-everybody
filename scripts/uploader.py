#!/usr/bin/env python3
"""Tiny HTTPS web uploader for the NAV ÁNYK installer.

Upload the NAV installer and it prepares + launches it:
  * .exe (WinRAR SFX) -> unrar-extracts abevjava_install.jar
  * .jar              -> used as-is (no extraction)
then it starts the installer's GUI on the noVNC display for you to click through.
Because the app installs into the /data volume, you only do this once.
"""
import cgi
import html
import os
import shutil
import ssl
import subprocess
import zipfile
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PORT = 8081
INCOMING = "/data/incoming"
CERT = "/data/novnc.pem"
APP_DIR = "/data/abevjava"
DATA_DIR = "/data/abevjava-data"

# The installer normally generates these launcher scripts; the app payload
# (application/) inside the installer jar does not contain them, so we write
# them ourselves after extracting the app.
SETENV = 'MEMORY_OPTS="-Xms128m -Xmx256m"\nTUNING_OPTS=\nXML_OPTS=-DentityExpansionLimit=128000\n'
ABEVJAVA_START = (
    "#!/bin/sh\n. ./setenv\n"
    "exec java -XX:+IgnoreUnrecognizedVMOptions --add-modules=java.se.ee "
    "$MEMORY_OPTS $XML_OPTS -jar abevjava.jar cfg=cfg.enyk \"$1\" \"$2\" \"$3\"\n"
)

PAGE = """<!doctype html><html lang="hu"><head><meta charset="utf-8">
<title>ÁNYK telepítő feltöltése</title>
<style>body{{font-family:sans-serif;max-width:640px;margin:40px auto;padding:0 16px}}
h2{{color:#1565c0}}
.box{{border:2px dashed #888;padding:24px;border-radius:8px}}
.msg{{padding:10px;border-radius:6px;background:#eef}}code{{background:#eee;padding:1px 4px}}
button{{background:#1565c0;color:#fff;border:none;padding:10px 18px;border-radius:6px;font-size:15px;cursor:pointer}}
button:hover{{background:#0d47a1}}
.row{{display:flex;justify-content:space-between;align-items:center;gap:12px}}
.pathrow{{margin-top:14px;color:#333}}
.pathinput{{padding:6px 8px;font-size:14px;width:230px;border:1px solid #999;border-radius:4px}}
.browsebtn{{display:inline-block;background:#fff;color:#1565c0;border:2px solid #1565c0;padding:8px 16px;border-radius:6px;font-size:15px;cursor:pointer}}
.browsebtn:hover{{background:#e3f0ff}}
.fname{{margin-left:10px;color:#333}}
.right{{text-align:right}}</style>
</head><body>
<h2>ÁNYK telepítő fájl</h2>
<p>Töltsd fel a NAV telepítőt — <b>.exe</b> vagy <b>.jar</b>:</p>
<div class="box"><form method="post" enctype="multipart/form-data">
<div class="row">
<div><input id="f" type="file" name="file" accept=".exe,.jar" required style="display:none"
 onchange="document.getElementById('fn').textContent=this.files[0]?this.files[0].name:''">
<label for="f" class="browsebtn">Fájl kiválasztása</label>
<span id="fn" class="fname"></span></div>
<button type="submit">Feltöltés</button></div>
</form></div>
{msg}
<p>Feltöltés után nyisd meg a <a id="vnclink" href="/anyk_java.html" target="_blank">következő felületet</a>.</p>
<script>document.getElementById("vnclink").href=location.protocol+"//"+location.hostname+":6080/anyk_java.html";</script>
</body></html>"""


class Handler(BaseHTTPRequestHandler):
    def _page(self, msg=""):
        block = f'<p class="msg">{html.escape(msg)}</p>' if msg else ""
        body = PAGE.format(msg=block).encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        self._page()

    def do_POST(self):
        form = cgi.FieldStorage(fp=self.rfile, headers=self.headers,
                                environ={"REQUEST_METHOD": "POST",
                                         "CONTENT_TYPE": self.headers["Content-Type"]})
        item = form["file"] if "file" in form else None
        if item is None or not item.filename:
            return self._page("Nincs kiválasztott fájl.")

        os.makedirs(INCOMING, exist_ok=True)
        name = os.path.basename(item.filename)
        dest = os.path.join(INCOMING, name)
        with open(dest, "wb") as fh:
            fh.write(item.file.read())

        app_dir = (form.getfirst("path") or APP_DIR).strip() or APP_DIR
        try:
            jar = self._prepare(dest, name)
            self._install(jar, app_dir)
        except Exception as exc:
            return self._page(f"Hiba a telepítésnél: {exc}")
        self._page(f"Telepítve ide: {app_dir}. Az ÁNYK elindult — nyisd meg a noVNC felületet.")

    def _prepare(self, path, name):
        low = name.lower()
        if low.endswith(".jar"):
            return path
        if low.endswith(".exe"):
            # WinRAR SFX -> pull out abevjava_install.jar (no re-compression)
            subprocess.run(["unrar", "e", "-y", path, "abevjava_install.jar"],
                           cwd=INCOMING, check=True,
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            jar = os.path.join(INCOMING, "abevjava_install.jar")
            if not os.path.exists(jar):
                raise RuntimeError("nem sikerült kicsomagolni az abevjava_install.jar-t")
            return jar
        raise RuntimeError("csak .exe vagy .jar tölthető fel")

    def _install(self, jar, app_dir):
        """Extract the app payload (application/) from the installer jar straight
        into `app_dir`, write the launcher, remember the path, and (re)start ÁNYK
        — no GUI installer, no folder prompts. Whatever path the user gives is
        stored in /data/.app_path so it also persists across restarts."""
        tmp = "/data/_extract"
        shutil.rmtree(tmp, ignore_errors=True)
        with zipfile.ZipFile(jar) as z:
            members = [m for m in z.namelist() if m.startswith("application/")]
            if not any(m.endswith("application/abevjava.jar") for m in members):
                raise RuntimeError("a feltöltött fájl nem ÁNYK-telepítő (nincs application/abevjava.jar)")
            z.extractall(tmp, members)

        shutil.rmtree(app_dir, ignore_errors=True)
        os.makedirs(os.path.dirname(app_dir) or "/", exist_ok=True)
        shutil.move(os.path.join(tmp, "application"), app_dir)
        shutil.rmtree(tmp, ignore_errors=True)

        with open(os.path.join(app_dir, "setenv"), "w") as fh:
            fh.write(SETENV)
        start = os.path.join(app_dir, "abevjava_start")
        with open(start, "w") as fh:
            fh.write(ABEVJAVA_START)
        os.chmod(start, 0o755)
        os.makedirs(DATA_DIR, exist_ok=True)
        with open("/data/.app_path", "w") as fh:  # remembered by run-anyk.sh
            fh.write(app_dir)

        subprocess.run(["pkill", "-f", "abevjava.jar"], check=False)
        log = open("/data/anyk.log", "w")
        subprocess.Popen(["/opt/anyk/run-anyk.sh"],
                         env=dict(os.environ, DISPLAY=":0"),
                         stdout=log, stderr=log,
                         stdin=subprocess.DEVNULL, start_new_session=True)

    def log_message(self, *_):
        pass


def main():
    httpd = ThreadingHTTPServer(("0.0.0.0", PORT), Handler)
    if os.path.exists(CERT):
        ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        ctx.load_cert_chain(CERT)
        httpd.socket = ctx.wrap_socket(httpd.socket, server_side=True)
    httpd.serve_forever()


if __name__ == "__main__":
    main()
