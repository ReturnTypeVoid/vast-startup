#!/usr/bin/env bash

URL="beta.jabbercracky.com"

# --- Argument Parsing ---
if [[ "$#" -eq 0 ]]; then
    echo "Error: no arguments supplied"
    echo "Usage: $0 --username USER --password PASS"
    exit 1
fi

while [[ "$#" -gt 0 ]]; do
    case $1 in
        --username) USERNAME="$2"; shift ;;
        --password) PASSWORD="$2"; shift ;;
        --help)
            echo "Usage: $0 --username USER --password PASS"
            exit 0
            ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
    shift
done

if [[ -z "$USERNAME" || -z "$PASSWORD" ]]; then
    echo "Missing credentials."
    exit 1
fi

# --- ASCII Art ---
cat << 'EOF'
         _       _     _                                  _
        | |     | |   | |                                | |
        | | __ _| |__ | |__   ___ _ __ ___ _ __ __ _  ___| | ___   _ ©
    _   | |/ _` | '_ \| '_ \ / _ \ '__/ __| '__/ _` |/ __| |/ / | | |
   | |__| | (_| | |_) | |_) |  __/ | | (__| | | (_| | (__|   <| |_| |
    \____/ \__,_|_.__/|_.__/ \___|_|  \___|_|  \__,_|\___|_|\_\\__, |
                                                                __/ |
                                                               |___/
EOF
echo "                                  $URL                         "
echo "                                  https://discord.gg/7n7nw8cF2B"

sleep 1.5
echo
echo "Logging in and retrieving auth token..."

AUTH_TOKEN=$(curl -s -X POST "https://$URL/api/login" \
  -H "Content-Type: application/json" \
  -d "{\"username\":\"$USERNAME\",\"password\":\"$PASSWORD\"}" | jq -r '.token')

if [[ "$AUTH_TOKEN" == "null" || -z "$AUTH_TOKEN" ]]; then
    echo "Login failed. Check your credentials."
    exit 1
fi

clear
echo "Fetching game list..."

RESPONSE=$(curl -s -X GET "https://$URL/api/game/all" \
  -H "Cookie: auth_token=$AUTH_TOKEN")

mapfile -t IDS      < <(echo "$RESPONSE" | jq -r '.games[] | .id')
mapfile -t NAMES    < <(echo "$RESPONSE" | jq -r '.games[] | .name')
mapfile -t STATUSES < <(echo "$RESPONSE" | jq -r '.games[] | .status')
mapfile -t ENDS     < <(echo "$RESPONSE" | jq -r '.games[] | .ends_at')

echo
echo "Available Games:"
echo "----------------"
printf "%-4s %-30s %-18s %-10s\n" "No." "Game Name" "Time Left" "Status"
printf -- "---- ------------------------------ ------------------ ----------\n"

for i in "${!IDS[@]}"; do
  now_epoch=$(date -u +%s)
  ends_at_raw="${ENDS[$i]}"

  if [[ -n "$ends_at_raw" && "$ends_at_raw" != "null" ]]; then
    ends_at_clean="${ends_at_raw%%.*}"
    ends_at_clean="${ends_at_clean/Z/}"
    ends_at_clean="${ends_at_clean/T/ } UTC"
    if end_epoch=$(date -d "$ends_at_clean" +%s 2>/dev/null); then
      seconds_left=$((end_epoch - now_epoch))
    else
      seconds_left=0
    fi
  else
    seconds_left=0
  fi

  if (( seconds_left > 0 )); then
    hours=$((seconds_left / 3600))
    minutes=$(( (seconds_left % 3600) / 60 ))
    TIME_LEFT="${hours} Hrs, ${minutes} Mins"
  else
    TIME_LEFT="Expired"
  fi

  printf "%-4d %-30s %-18s %-10s\n" \
    $((i+1)) \
    "${NAMES[$i]}" \
    "$TIME_LEFT" \
    "${STATUSES[$i]}"
done

echo
read -p "Select a game by number: " SELECTION

if [[ "$SELECTION" =~ ^[0-9]+$ ]] && (( SELECTION >= 1 && SELECTION <= ${#IDS[@]} )); then
  GAME_ID="${IDS[$((SELECTION-1))]}"
  GAME_NAME="${NAMES[$((SELECTION-1))]}"
  echo
  echo "Selected: $GAME_NAME"
  echo "Game ID: $GAME_ID"
else
  echo "Invalid selection."
  exit 1
fi

# --- Extract hashlists from selected game ---
sleep 1
clear
echo "Fetching hashlists for: $GAME_NAME"

mapfile -t HASHLIST_IDS < <(
  echo "$RESPONSE" |
  jq -r --arg gid "$GAME_ID" '.games[] | select(.id == $gid) | .hashlists[].id'
)

HASHLIST_COUNT=${#HASHLIST_IDS[@]}

if (( HASHLIST_COUNT == 0 )); then
  echo "No hashlists found for this game."
  exit 1
elif (( HASHLIST_COUNT == 1 )); then
  HASHLIST="${HASHLIST_IDS[0]}"
  echo
  echo "Only one hashlist available for this game. Automatically selected:"
  echo "Hashlist ID: $HASHLIST"
else
  echo
  echo "Available Hashlists:"
  echo "--------------------"
  printf "%-4s %-36s\n" "No." "Hashlist ID"
  printf "%-4s %-36s\n" "----" "------------------------------------"

  for i in "${!HASHLIST_IDS[@]}"; do
    printf "%-4d %-36s\n" $((i+1)) "${HASHLIST_IDS[$i]}"
  done

  echo
  read -p "Select a hashlist by number: " HL_SELECTION

  if [[ "$HL_SELECTION" =~ ^[0-9]+$ ]] && (( HL_SELECTION >= 1 && HL_SELECTION <= HASHLIST_COUNT )); then
    HASHLIST="${HASHLIST_IDS[$((HL_SELECTION-1))]}"
    echo
    echo "Selected Hashlist ID: $HASHLIST"
  else
    echo "Invalid selection."
    exit 1
  fi
fi

# --- Action Menu ---
while true; do
  clear
  echo "Selected Hashlist ID: $HASHLIST"
  echo
  echo "Select an action:"
  echo "1) Submit Found Hashes"
  echo "2) Download Remaining Hashes"
  echo "3) Download My Found Hashes"
  echo "4) Exit"
  read -p "Enter choice [1-4]: " ACTION

  case "$ACTION" in
    1)
      echo
      read -e -p "Enter path to your founds file: " FOUND_PATH

      if [[ ! -f "$FOUND_PATH" ]]; then
        echo "File not found: $FOUND_PATH"
        continue
      fi

      echo "Submitting found hashes..."
      RESPONSE=$(curl -sS -X POST \
        -F "file=@${FOUND_PATH}" \
        -H "Cookie: auth_token=$AUTH_TOKEN" \
        "https://$URL/api/game/$GAME_ID/$HASHLIST/submit")

      echo "Server response:"
      echo "$RESPONSE"
      ;;

    2)
      echo
      read -e -p "Enter filename to save remaining hashes: " REM_FILE
      if [[ -z "$REM_FILE" ]]; then
        echo "No filename provided. Skipping."
        continue
      fi
      EXPANDED_REM_FILE=$(eval echo "$REM_FILE")
      mkdir -p "$(dirname "$EXPANDED_REM_FILE")"

      echo "Downloading remaining hashes to $EXPANDED_REM_FILE..."
      curl -sS -H "Accept: text/plain" \
        -H "Cookie: auth_token=$AUTH_TOKEN" \
        "https://$URL/api/game/$GAME_ID/$HASHLIST/left" >> "$EXPANDED_REM_FILE"
      echo "Done."
      ;;

    3)
      echo
      read -e -p "Enter filename to save your found hashes: " FOUND_FILE
      if [[ -z "$FOUND_FILE" ]]; then
        echo "No filename provided. Skipping."
        continue
      fi
      EXPANDED_FOUND_FILE=$(eval echo "$FOUND_FILE")
      mkdir -p "$(dirname "$EXPANDED_FOUND_FILE")"

      echo "Downloading your found hashes to $EXPANDED_FOUND_FILE..."
      curl -sS -H "Accept: text/plain" \
        -H "Cookie: auth_token=$AUTH_TOKEN" \
        "https://$URL/api/game/$GAME_ID/$HASHLIST/found" >> "$EXPANDED_FOUND_FILE"
      echo "Done."
      ;;

    4)
      echo "Exiting."
      break
      ;;

    *)
      echo "Invalid option."
      ;;
  esac
done