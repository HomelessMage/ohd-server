# Operation: Harsh Doorstop — dedicated server
# Base image ships a ready-to-use steamcmd + an unprivileged `steam` user.
FROM cm2network/steamcmd:root

LABEL maintainer="HomelessMage"
LABEL game="Operation: Harsh Doorstop Dedicated Server"

# Steam app id of the dedicated server, and the workshop app id used for mods.
ENV STEAM_APP_ID=950900 \
    WORKSHOP_APP_ID=736590 \
    OHD_DIR=/home/steam/ohd \
    STEAMCMD=/home/steam/steamcmd/steamcmd.sh \
    DEBIAN_FRONTEND=noninteractive

# A couple of runtime niceties (locales for UE4, procps for `ps`/healthchecks).
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends ca-certificates locales procps; \
    rm -rf /var/lib/apt/lists/*

# Default server config templates, baked in and seeded into the bind-mounted
# config dir on first run (entrypoint copies only files that don't exist yet).
COPY config.example/ /opt/ohd-default-config/
COPY entrypoint.sh /entrypoint.sh

# Pre-create the directory tree that the compose bind mount points into.
# Otherwise the Docker daemon creates the missing parents inside the data
# volume as root, and the steam user can no longer write next to them.
RUN chmod +x /entrypoint.sh \
 && mkdir -p "${OHD_DIR}/HarshDoorstop/Mods" \
             "${OHD_DIR}/HarshDoorstop/Saved/Config/LinuxServer" \
 && chown -R steam:steam "${OHD_DIR}" /opt/ohd-default-config

USER steam
WORKDIR ${OHD_DIR}

# game / game+1 / steam query / query+1  (all UDP) — override via .env if needed
EXPOSE 7777/udp 7778/udp 27005/udp 27006/udp

ENTRYPOINT ["/entrypoint.sh"]
