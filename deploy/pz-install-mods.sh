#!/bin/bash
# Downloads all mods from a Steam Workshop collection and wires them into
# the PZ server config.  Retries failed items up to MAX_RETRIES times.
set -eo pipefail

COLLECTION_ID="$1"
MAX_RETRIES=5
STEAMCMD="/home/pzserver/.steam/steamcmd/steamcmd.sh"
WORKSHOP_DIR="/mnt/data/workshop"
MODS_DIR="/mnt/data/saves/mods"       # PZ reads user mods from <cachedir>/mods/
CONFIG_DIR="/mnt/data/saves/Server"
SERVER_NAME="zomboid"

# ── Fetch mod IDs from the Steam Web API ──────────────────────────────
echo "[mods] Fetching collection $COLLECTION_ID..."
RESPONSE=$(curl -sf -X POST \
  "https://api.steampowered.com/ISteamRemoteStorage/GetCollectionDetails/v1/" \
  -d "collectioncount=1&publishedfileids[0]=$COLLECTION_ID")

readarray -t MOD_IDS < <(echo "$RESPONSE" | python3 -c "
import sys, json
data = json.load(sys.stdin)
items = data['response']['collectiondetails'][0].get('children', [])
for item in items:
    print(item['publishedfileid'])
")

if [ ${#MOD_IDS[@]} -eq 0 ]; then
  echo "[mods] No mods found in collection $COLLECTION_ID — check the ID."
  exit 1
fi
echo "[mods] Found ${#MOD_IDS[@]} mods: ${MOD_IDS[*]}"

# ── Download with retries ─────────────────────────────────────────────
# Each pass only retries items whose workshop directory is still absent.
mkdir -p "$WORKSHOP_DIR" "$MODS_DIR"

for attempt in $(seq 1 $MAX_RETRIES); do
  MISSING=()
  for ID in "${MOD_IDS[@]}"; do
    MOD_PATH="$WORKSHOP_DIR/steamapps/workshop/content/108600/$ID"
    if [ ! -d "$MOD_PATH" ] || [ -z "$(ls -A "$MOD_PATH" 2>/dev/null)" ]; then
      MISSING+=("$ID")
    fi
  done

  if [ ${#MISSING[@]} -eq 0 ]; then
    echo "[mods] All mods present after $attempt attempt(s)."
    break
  fi

  echo "[mods] Attempt $attempt/$MAX_RETRIES — downloading ${#MISSING[@]} missing item(s): ${MISSING[*]}"

  WORKSHOP_ARGS=""
  for ID in "${MISSING[@]}"; do
    WORKSHOP_ARGS="$WORKSHOP_ARGS +workshop_download_item 108600 $ID"
  done

  timeout 300 "$STEAMCMD" \
    +force_install_dir "$WORKSHOP_DIR" \
    +login anonymous \
    $WORKSHOP_ARGS \
    +quit || true   # non-zero (incl. 124 = timeout) means partial; retry loop handles it

  if [ $attempt -eq $MAX_RETRIES ] && [ ${#MISSING[@]} -gt 0 ]; then
    echo "[mods] WARNING: gave up on ${#MISSING[@]} item(s): ${MISSING[*]}"
  fi
done

# ── Symlink mods into <cachedir>/mods/ and collect names ─────────────
WORKSHOP_ITEMS=()
MOD_NAMES=()
for ID in "${MOD_IDS[@]}"; do
  MOD_CONTENT="$WORKSHOP_DIR/steamapps/workshop/content/108600/$ID"
  [ -d "$MOD_CONTENT" ] || continue

  while IFS= read -r MOD_INFO_FILE; do
    MOD_ID_NAME=$(grep -i '^id=' "$MOD_INFO_FILE" | head -1 | cut -d= -f2 | tr -d '[:space:]\r')
    [ -n "$MOD_ID_NAME" ] || continue
    MOD_NAMES+=("$MOD_ID_NAME")
    # PZ picks up mods from <cachedir>/mods/<ModName>/
    ln -sfn "$(dirname "$MOD_INFO_FILE")" "$MODS_DIR/$MOD_ID_NAME"
  done < <(find "$MOD_CONTENT" -name "mod.info" 2>/dev/null)

  WORKSHOP_ITEMS+=("$ID")
done

if [ ${#MOD_NAMES[@]} -eq 0 ]; then
  echo "[mods] WARNING: no mod.info files found — mods may not have downloaded correctly."
  exit 0
fi

MOD_NAMES_STR=$(IFS=';'; echo "${MOD_NAMES[*]}")
WORKSHOP_ITEMS_STR=$(IFS=';'; echo "${WORKSHOP_ITEMS[*]}")

# ── Inject into the server config (must already exist from first run) ─
CONFIG_FILE="$CONFIG_DIR/$SERVER_NAME.ini"
if [ ! -f "$CONFIG_FILE" ]; then
  echo "[mods] ERROR: $CONFIG_FILE not found — run the server once first to generate it."
  exit 1
fi

if grep -q '^Mods=' "$CONFIG_FILE"; then
  sed -i "s|^Mods=.*|Mods=$MOD_NAMES_STR|" "$CONFIG_FILE"
else
  echo "Mods=$MOD_NAMES_STR" >> "$CONFIG_FILE"
fi

if grep -q '^WorkshopItems=' "$CONFIG_FILE"; then
  sed -i "s|^WorkshopItems=.*|WorkshopItems=$WORKSHOP_ITEMS_STR|" "$CONFIG_FILE"
else
  echo "WorkshopItems=$WORKSHOP_ITEMS_STR" >> "$CONFIG_FILE"
fi

echo "[mods] Done. Mods=$MOD_NAMES_STR | WorkshopItems=$WORKSHOP_ITEMS_STR"
