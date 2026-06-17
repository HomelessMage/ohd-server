#!/usr/bin/env bash
# List maps and factions found in every OHD workshop mod present in the docker
# volume. Reads them straight out of each mod's .pak index — no need for the
# mod to be enabled/loaded, only present in the volume.
#
# Usage:  ./list-mods.sh [container-name]      (default container: ohd-server)
set -euo pipefail

CONTAINER="${1:-ohd-server}"
WORKSHOP_APP_ID="${WORKSHOP_APP_ID:-736590}"
OHD_DIR="${OHD_DIR:-/home/steam/ohd}"

if ! docker ps --format '{{.Names}}' | grep -qx "$CONTAINER"; then
  echo "Container '$CONTAINER' is not running. Start it: docker compose up -d" >&2
  exit 1
fi

docker exec -i -e WS="$WORKSHOP_APP_ID" -e OHD="$OHD_DIR" "$CONTAINER" bash -s <<'IN'
root="$OHD/steamapps/workshop/content/$WS"
[ -d "$root" ] || { echo "No workshop content at $root"; exit 0; }

# things that live in /Factions/ but aren't selectable factions (vehicles/props)
VEH='UAZ|URAL|Truck|Pickup|Transport|Hunter|Logistical|Vehicle|Heli|BTR|BMP|Technical|Boat|Tank|Car|Jeep|Cap[Ii]con|[Ff]lag'
# lighting / streaming sublevels that aren't playable maps
LIT='^LL_|lighting|sublevel|overcast|cloudy|_sky$|skybox'

for moddir in "$root"/*/; do
  id="$(basename "$moddir")"
  name="$(find "$moddir" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null | head -n1)"
  echo "==================================================================="
  echo "Mod $id  (${name:-?})"

  paks="$(find "$moddir" -name '*.pak' 2>/dev/null)"
  [ -z "$paks" ] && { echo "  (no .pak found)"; continue; }

  for p in $paks; do
    maps="$(grep -aoE '[A-Za-z0-9_/]+\.umap' "$p" 2>/dev/null \
            | grep -oE '[^/]+$' | sed 's/\.umap$//' \
            | grep -viE "$LIT" | sort -u)"

    # factions = BPs under /Factions/  +  any *FactionInfo* anywhere, minus vehicles
    facs="$( { grep -aoE '[A-Za-z0-9_/]+/Factions/[A-Za-z0-9_/]+\.uasset' "$p" 2>/dev/null \
                 | grep -oE '[^/]+$' | sed 's/\.uasset$//';
               grep -aoE 'BP_[A-Za-z0-9_]*FactionInfo[A-Za-z0-9_]*' "$p" 2>/dev/null; } \
             | grep -E '^BP_' | grep -viE "$VEH" | sort -u)"

    [ -n "$maps" ] && { echo "  Maps:";     echo "$maps" | sed 's/^/    /'; }
    [ -n "$facs" ] && { echo "  Factions:"; echo "$facs" | sed 's/^/    /'; }
    [ -z "$maps$facs" ] && echo "  (no maps or factions detected)"
  done
done
exit 0
IN
