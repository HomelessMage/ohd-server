#!/usr/bin/env bash
# Operation: Harsh Doorstop dedicated-server entrypoint.
# update server -> download+symlink mods -> launch with args from config/Server.args
set -euo pipefail

OHD_DIR="${OHD_DIR:-/home/steam/ohd}"
STEAMCMD="${STEAMCMD:-/home/steam/steamcmd/steamcmd.sh}"
STEAM_APP_ID="${STEAM_APP_ID:-950900}"
WORKSHOP_APP_ID="${WORKSHOP_APP_ID:-736590}"

MODS_DIR="${OHD_DIR}/HarshDoorstop/Mods"
CONFIG_DIR="${OHD_DIR}/HarshDoorstop/Saved/Config/LinuxServer"
DEFAULT_CONFIG="/opt/ohd-default-config"
BIN="${OHD_DIR}/HarshDoorstop/Binaries/Linux/HarshDoorstopServer-Linux-Shipping"

# ---- the only tunables left in the environment / .env ----
GAME_PORT="${GAME_PORT:-7777}"
QUERY_PORT="${QUERY_PORT:-27005}"
MOD_IDS="${MOD_IDS:-}"
UPDATE_ON_START="${UPDATE_ON_START:-1}"
VALIDATE="${VALIDATE:-1}"

mkdir -p "${MODS_DIR}" "${CONFIG_DIR}"

# 1) install / update the dedicated server -----------------------------------
if [ "${UPDATE_ON_START}" = "1" ]; then
  echo ">>> Updating OHD dedicated server (app ${STEAM_APP_ID}) ..."
  validate=""; [ "${VALIDATE}" = "1" ] && validate="validate"
  "${STEAMCMD}" +force_install_dir "${OHD_DIR}" \
                +login anonymous \
                +app_update "${STEAM_APP_ID}" ${validate} \
                +quit
fi

# 2) workshop mods: download + (re)create symlinks into HarshDoorstop/Mods ----
if [ -n "${MOD_IDS}" ]; then
  echo ">>> Refreshing mod symlinks ..."
  find "${MODS_DIR}" -maxdepth 1 -type l -delete 2>/dev/null || true
  for id in ${MOD_IDS}; do
    echo ">>> Downloading workshop item ${id} (app ${WORKSHOP_APP_ID}) ..."
    "${STEAMCMD}" +force_install_dir "${OHD_DIR}" \
                  +login anonymous \
                  +workshop_download_item "${WORKSHOP_APP_ID}" "${id}" ${validate} \
                  +quit
    src="${OHD_DIR}/steamapps/workshop/content/${WORKSHOP_APP_ID}/${id}"
    if [ -d "${src}" ]; then
      # the workshop item holds one folder named after the mod
      inner="$(find "${src}" -mindepth 1 -maxdepth 1 -type d | head -n1)"
      [ -n "${inner}" ] && ln -sfn "${inner}" "${MODS_DIR}/$(basename "${inner}")"
    else
      echo "!!! WARNING: mod ${id} did not download to ${src}"
    fi
  done
fi

# 3) seed default config the first time only (never clobber edited files) -----
for f in Game.ini Engine.ini Admins.cfg MapCycle.cfg Server.args; do
  if [ -f "${DEFAULT_CONFIG}/${f}" ] && [ ! -f "${CONFIG_DIR}/${f}" ]; then
    cp "${DEFAULT_CONFIG}/${f}" "${CONFIG_DIR}/${f}"
    echo ">>> Seeded default ${f}"
  fi
done

# 4) launch -------------------------------------------------------------------
chmod +x "${BIN}" 2>/dev/null || true

if [ -s "${CONFIG_DIR}/MapCycle.cfg" ]; then
  echo ">>> Map cycle (config/MapCycle.cfg):"
  sed 's/^/      /' "${CONFIG_DIR}/MapCycle.cfg"
fi

# The whole launch line (map URL, gamemode, factions, server name, flags)
# lives in config/Server.args — edit it on the host. Comment/blank lines are
# skipped, the rest is joined into one command line. Ports are appended from
# .env so they always match the docker port mappings; don't put them in the
# file.
ARGS_FILE="${CONFIG_DIR}/Server.args"
if [ ! -s "${ARGS_FILE}" ]; then
  echo "!!! ${ARGS_FILE} is missing/empty — falling back to AAS-TestMap"
  echo 'AAS-TestMap -log' > "${ARGS_FILE}"
fi
LAUNCH_LINE="$(grep -vE '^[[:space:]]*(#|$)' "${ARGS_FILE}" | tr '\n' ' ')"

echo ">>> Launching OHD server:"
echo "    ${BIN} ${LAUNCH_LINE} -Port=${GAME_PORT} -QueryPort=${QUERY_PORT}" \
  | sed -E 's/(Password=)[^?" ]+/\1***/g'

eval "set -- ${LAUNCH_LINE}"
exec "${BIN}" "$@" -Port="${GAME_PORT}" -QueryPort="${QUERY_PORT}"
