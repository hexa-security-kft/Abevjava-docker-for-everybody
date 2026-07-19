#!/bin/sh
# Bring up a virtual X display, publish it over noVNC *with HTTPS + a VNC
# password*, wire the ÁNYK data paths into the persistent /data volume, and
# auto-launch ÁNYK. State (cert, password, app, forms) lives in /data.
export DISPLAY=:0
mkdir -p /data /data/abevjava-data /root/.fluxbox /root/.abevjava

# --- First-run seed: copy the baked-in ÁNYK program into the /data volume.
# Only if the image actually carries the program (app/ was populated at build
# time). On a clean public clone app/ is empty -> no seed -> install once with
# install-anyk.sh. On your own build the program is baked in and just works.
if [ ! -x /data/abevjava/abevjava_start ] && [ -x /opt/abevjava-dist/abevjava_start ]; then
    echo "[*] seeding ÁNYK program into /data (first run) ..."
    mkdir -p /data/abevjava
    cp -a /opt/abevjava-dist/. /data/abevjava/
fi

# --- ÁNYK user-data pointer -> persistent /data location (regenerated each boot)
cat > /root/.abevjava/root.enyk <<'EOF'
prop.usr.naplo=/data/abevjava-data/naplo
prop.usr.kontroll=kontroll
prop.usr.saves=mentesek
prop.usr.tmp_calc=calc
prop.usr.ds_sent=KR/elkuldott
prop.usr.root=/data/abevjava-data
prop.usr.ds_dest=KR/kuldendo
prop.usr.tmp=tmp
prop.usr.frissitesek=/data/abevjava-data/frissitesek
prop.usr.archive=archivum
prop.usr.ds_src=KR/digitalis_alairas
prop.usr.import=import
prop.usr.settings=beallitasok
prop.usr.tmp_xml=xml
prop.usr.attachment=csatolmanyok
prop.usr.primaryaccounts=/data/abevjava-data/torzsadatok
EOF

# --- fluxbox right-click menu: relaunch ÁNYK after you close it
cat > /root/.fluxbox/menu <<'EOF'
[begin] (ANYK)
  [exec] (ÁNYK indítása) {/opt/anyk/run-anyk.sh}
  [separator]
  [reconfig] (Menü újratöltése)
  [restart] (Fluxbox újraindítása)
[end]
EOF

# --- self-signed TLS cert for HTTPS / wss (persisted, 10 years)
if [ ! -f /data/novnc.pem ]; then
    echo "[*] generating self-signed TLS certificate ..."
    openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj "/CN=abevjava.local" \
        -keyout /tmp/k.pem -out /tmp/c.pem >/dev/null 2>&1
    cat /tmp/c.pem /tmp/k.pem > /data/novnc.pem && rm -f /tmp/k.pem /tmp/c.pem
    chmod 600 /data/novnc.pem
fi

# --- custom entry page: HTTPS auto-connect (wss), no VNC password
cat > /usr/share/novnc/anyk_java.html <<'EOF'
<!DOCTYPE html><html lang="hu"><head><meta charset="utf-8"><title>ÁNYK</title>
<meta http-equiv="refresh" content="0; url=vnc.html?autoconnect=true&resize=remote&reconnect=true&encrypt=true">
</head><body style="font-family:sans-serif">ÁNYK betöltése…</body></html>
EOF

echo "[*] starting Xvfb ..."
# clear any stale X lock/socket from a previous run (survives `docker restart`),
# otherwise Xvfb thinks :0 is in use and refuses to start -> no display, no noVNC
rm -f /tmp/.X11-unix/X0 /tmp/.X0-lock 2>/dev/null
Xvfb :0 -screen 0 1280x900x24 -nolisten tcp -ac >/dev/null 2>&1 &
sleep 1
fluxbox >/dev/null 2>&1 &

echo "[*] starting VNC (no password) + noVNC (HTTPS) ..."
x11vnc -display :0 -forever -shared -localhost -nopw -rfbport 5900 -bg -quiet >/dev/null 2>&1
websockify --web=/usr/share/novnc --cert=/data/novnc.pem --ssl-only 8080 localhost:5900 >/dev/null 2>&1 &

# --- web uploader (HTTPS :8081): drop in the NAV .exe/.jar to (re)install ÁNYK
python3 /opt/anyk/uploader.py >/dev/null 2>&1 &

cat <<EOF2

======================================================================
  Nyisd meg (HTTPS):  https://localhost:6080/anyk_java.html
  (self-signed cert -> a bongeszo egyszer figyelmeztet, fogadd el)
======================================================================
EOF2

if [ -x /data/abevjava/abevjava_start ] || [ -x /usr/share/abevjava/abevjava_start ]; then
    echo "[*] launching ÁNYK ..."
    /opt/anyk/run-anyk.sh >/dev/null 2>&1 &
fi

exec tail -f /dev/null
