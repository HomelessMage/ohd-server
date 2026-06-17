# Operation: Harsh Doorstop — Dockerized dedicated server

Containerized OHD dedicated server. The ~7 GB game install and the workshop
mods are downloaded **at runtime** via `steamcmd` into a persistent Docker
volume — nothing huge is baked into the image, and updates don't require a
rebuild. This mirrors the host-side `ohd.sh` workflow, just inside a container.

* Steam app (server): **950900** (anonymous login — no Steam account needed)
* Workshop app (mods): **736590**
* Binary: `HarshDoorstop/Binaries/Linux/HarshDoorstopServer-Linux-Shipping`

## Layout

```
ohd-server/
├─ Dockerfile            # cm2network/steamcmd base + locales/procps
├─ entrypoint.sh         # update server -> download+symlink mods -> launch
├─ docker-compose.yml    # ports + persistent volume + config bind-mount
├─ list-mods.sh          # list maps + faction IDs from every installed mod
├─ .env.example          # template -> copy to .env (gitignored)
├─ config.example/       # template configs -> copy to config/ (gitignored)
└─ config/               # ALL gameplay config, bind-mounted live (not in git):
   ├─ Server.args        #   launch line (map, gamemode, factions, flags)
   ├─ MapCycle.cfg       #   map rotation, one map per line
   ├─ Game.ini           #   server rules / RCON / balance
   ├─ Engine.ini         #   engine cvars
   └─ Admins.cfg         #   SteamID64 list
```

`config/` and `.env` are gitignored (they hold live, host-specific settings and
the game rewrites files in `config/` at runtime). The committed templates are
`config.example/` and `.env.example`.

## Quick start

```bash
cd ohd-server
cp -r config.example config        # your live config (edit these)
cp .env.example .env               # ports, mod IDs, steamcmd flags
# edit .env and config/ to taste, then:
docker compose up -d --build       # first run downloads ~7 GB into a volume
docker compose logs -f             # watch it install + boot
```

First boot takes a while (game + any mods download). Subsequent starts are fast
because everything lives in the `ohd-data` named volume. With no mods set
(`MOD_IDS=` empty) the default `config/Server.args` boots the stock `Jaziira`
map, so it works out of the box.

Stop / restart / update:

```bash
docker compose down               # stop
docker compose up -d              # start (re-checks updates on boot)
docker compose restart            # quick restart
```

## Configuration

Split is simple: `.env` = infrastructure (ports, mod IDs, steamcmd), `config/`
= everything gameplay, edited by hand and bind-mounted into the container.

* **Launch line** (boot map, gamemode, factions, bots, tickets, server name,
  RCON flags) → `config/Server.args`. Comment/blank lines are skipped, the
  rest is joined into one command line. `-Port`/`-QueryPort` are appended
  automatically from `.env` — don't put them in the file. Restart to apply:
  `docker compose restart`.
* **Server rules / balance** → `config/Game.ini` (applies on map change).
* **Mods** → list IDs in `.env` (`MOD_IDS=`), then reference their maps /
  gamemodes / factions in `config/Server.args`. Run `./list-mods.sh` to dump
  every map name and faction ID found in the installed mods.

## Map rotation (MapCycle.cfg)

`config/MapCycle.cfg` — one map name per line, plain text, **no comments**.
It is bind-mounted live, so edits on the host apply at the next map change
without a restart. The map at the start of `Server.args` is only the boot map.

**OHD has no per-map parameters**: the `?Game=`/faction/bot/ticket options in
`Server.args` apply to *every* map in the cycle. Two sane configurations:

* **Themed rotation** (default here): modern maps only, modded factions set.
* **Mixed-era vanilla rotation**: put any maps in the cycle, but drop `?Game=`
  and the faction overrides from `Server.args` — each map then loads its own
  era-appropriate defaults.

<details>
<summary>Vanilla maps (AAS)</summary>

`AlDhakir` `Argonne` `Carentan` `Jaziira` `Khafji` `LamDong` `MonteCassino`
`OmahaBeach` `Risala` `SaintQuentin` `TanBinh`
</details>

<details>
<summary>Vanilla maps (Skirmish)</summary>

`AlDhakir_Skirmish_AbandonedApartments` `AlDhakir_Skirmish_DesertSettlement`
`AlDhakir_Skirmish_WadiFarmstead` `Argonne_Skirmish_Bunker`
`Argonne_Skirmish_EastTrenches` `Argonne_Skirmish_Ruins`
`Argonne_Skirmish_WestTrenches` `Carentan_Skirmish_Church`
`Jaziira_Skirmish_City` `Khafji_Skirmish_ConstructionSite`
`Khafji_Skirmish_IndustrialSector` `LamDong_Skirmish_Jungle`
`LamDong_Skirmish_Outpost` `LamDong_Skirmish_RiceFields`
`LamDong_Skirmish_Village` `Montecassino_Skirmish_Castle`
`Montecassino_Skirmish_Villa` `OmahaBeach_Skirmish_Beachhead`
`OmahaBeach_Skirmish_Town` `Risala_Skirmish_Highway`
`Risala_Skirmish_Shipyard` `SaintQuentin_Skirmish_NoMansLand`
`TanBinh_Skirmish_ScorchedFields` `TrainingGrouds_Skirmish_Killhouse`
`TrainingGrouds_Skirmish_UrbanComplex`
</details>

<details>
<summary>Vanilla factions</summary>

| Era | BLUFOR / OPFOR classes |
|-----|------------------------|
| Modern | `BP_HDFactionInfo_PMC`, `BP_HDFactionInfo_Insurgents`, `BP_HDFactionInfo_PMC_East` |
| Gulf/Cold War | `BP_HDFactionInfo_UnitedStates`, `BP_HDFactionInfo_UnitedStates_M81`, `BP_HDFactionInfo_Russians`, `BP_HDFactionInfo_Russians_VDV` |
| Vietnam | `BP_RSFactionInfo_USMC`, `BP_RSFactionInfo_NVA` |
| WW2 | `BP_OOFactionInfo_USA`, `BP_OOFactionInfo_USRangers`, `BP_OOFactionInfo_Germany`, `BP_OOFactionInfo_Wehrmacht` |
| WW1 | `BP_OMFactionInfo_UnitedStates`, `BP_OMFactionInfo_Germany` |
| Training | `BP_HDFactionInfo_TG_BluFor`, `BP_HDFactionInfo_TG_OpFor` |
</details>

## Discovering mod content

Mods ship maps / factions as cooked `.pak` files, so their names aren't obvious.
`list-mods.sh` execs into the running container and reads every mod `.pak` in
the volume, printing the playable maps and faction IDs you can drop into
`Server.args` / `MapCycle.cfg`:

```bash
./list-mods.sh                 # default container: ohd-server
./list-mods.sh <container>     # custom container name
```

It filters out lighting sublevels and vehicle blueprints, and understands the
different faction naming schemes (`BP_HDFactionInfo_*`, `BP_DSFI_*`, …). The
heuristic isn't perfect — if a map fails to load (`failed to resolve …umap` in
the logs) the name was a sublevel; pick another from the list.

## RCON

Off by default (`-DisableRCON` in `Server.args`). To enable, replace it with:

```
-EnableRCON -RCONPort=7779 -RCONPassword=<something strong>
```

Compose publishes the port **on 127.0.0.1 only** — connect through an SSH
tunnel (`ssh -L 7779:localhost:7779 pve-docker`). RCON lets you switch maps /
kick / change settings at runtime without restarting the container.

## Ports (UDP)

| Purpose          | Default | Env var           |
|------------------|---------|-------------------|
| Game             | 7777    | `GAME_PORT`       |
| Game +1          | 7778    | `GAME_PORT_PLUS1` |
| Steam query      | 27005   | `QUERY_PORT`      |
| Steam query +1   | 27006   | `QUERY_PORT_PLUS1`|
| RCON (TCP, localhost-only) | 7779 | `RCON_PORT` |

> To make the server reachable for others / appear in the in-game browser,
> the host must forward these UDP ports publicly. **Do not** bind them to
> `127.0.0.1` (that only allows localhost connections).

## Notes vs. the broken reference attempt

The earlier attempt failed for several reasons this setup fixes:

1. Wrong workshop app id (`950900` instead of **`736590`**) and a typo
   (`workkshop_download_item`) — mods never downloaded.
2. `+force_install_dir` was missing its path on the workshop lines.
3. Downloaded mods were never **symlinked** into `HarshDoorstop/Mods/`, so the
   game couldn't load them.
4. Ports were bound to `127.0.0.1`, so the server was unreachable from outside
   and never showed up in the server browser.
5. Game download ran at **build** time (`RUN`), bloating the image to 7 GB and
   coupling data to the image. Here it runs at **start** time into a volume.
