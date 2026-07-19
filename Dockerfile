# ---- builder stage: compile unrar (Alpine has no unar/unrar package) ----
# The NAV .exe installer is a WinRAR self-extracting archive; only unrar/unar
# reliably open it. We compile a tiny static-ish unrar and copy just the binary.
FROM alpine:3.20 AS unrar-builder
RUN apk add --no-cache build-base curl \
 && curl -fsSL https://www.rarlab.com/rar/unrarsrc-7.1.6.tar.gz -o /tmp/u.tar.gz \
 && tar xzf /tmp/u.tar.gz -C /tmp \
 && make -C /tmp/unrar \
 && cp /tmp/unrar/unrar /unrar

# ---- final image ----
# ÁNYK is a pure-Java Swing app, so we skip Wine and run it on a native OpenJDK.
# No x86 emulation: the image is the host's own arch (arm64 on Apple Silicon).
FROM alpine:3.20

ENV DEBIAN_FRONTEND=noninteractive \
    WINEDEBUG=-all \
    DISPLAY=:0

RUN apk add --no-cache \
        openjdk8-jre \
        fontconfig ttf-dejavu \
        xvfb x11vnc \
        novnc websockify \
        fluxbox \
        bash \
        openssl \
        ca-certificates
# ^ bash: the NAV installer (and some ÁNYK scripts) call /bin/bash, which
#   Alpine doesn't ship by default. python3 comes in via websockify (uploader).

# unrar for the web uploader's .exe extraction
COPY --from=unrar-builder /unrar /usr/local/bin/unrar

COPY scripts/ /opt/anyk/
RUN chmod +x /opt/anyk/*.sh

# Bake the (non-personal) ÁNYK program into the image as a pristine copy.
# On first run the entrypoint seeds it into the /data volume, so a fresh machine
# works with zero installation. Your personal forms/data never live in here.
COPY app/ /opt/abevjava-dist/

# noVNC (8080) + web uploader (8081)
EXPOSE 8080 8081
# /data holds the wine prefix, the app, your forms, TLS cert
VOLUME ["/data"]

ENTRYPOINT ["/opt/anyk/entrypoint.sh"]
