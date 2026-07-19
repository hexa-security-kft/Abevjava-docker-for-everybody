#!/bin/sh
# Launch ÁNYK via its official launcher. The install path chosen at upload time
# is remembered in /data/.app_path; otherwise fall back to the usual locations.
export DISPLAY=:0

CANDIDATES="$(cat /data/.app_path 2>/dev/null) /data/abevjava /usr/share/abevjava"
for d in $CANDIDATES; do
    if [ -x "$d/abevjava_start" ]; then
        cd "$d"
        echo "[*] launching ÁNYK from $d"
        exec ./abevjava_start
    fi
done

echo "ÁNYK is not installed yet. Upload the installer at https://<host>:6081/."
exit 1
