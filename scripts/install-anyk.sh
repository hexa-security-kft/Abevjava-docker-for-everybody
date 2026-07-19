#!/bin/sh
# Run the NAV Linux/Java ÁNYK installer (abevjava_install.jar) with native Java.
# Put the .jar into the host ./data folder first; it shows up here as /data/…
export DISPLAY=:0

INS=$(find /data -maxdepth 2 -iname 'abevjava_install*.jar' | head -1)
if [ -z "$INS" ]; then
    echo "error: abevjava_install.jar not found in /data."
    echo "Download the Linux ÁNYK installer from https://www.nav.gov.hu"
    echo "(Nyomtatványkitöltő programok) and copy it into ./data on the host."
    exit 1
fi

echo "[*] running installer: $INS"
echo "    When it asks for folders, use:  /data/abevjava  and  /data/abevjava-data"
exec java -jar "$INS"
