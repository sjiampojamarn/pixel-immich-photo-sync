#!/bin/bash

umask 000

## folders to work with
## /photos -- original location
## /files/PhotosPending -- pending files
## /files/PhotosSynced -- already synced
## /files -- default location for stats

shopt -s globstar

BASE_DIR="/files"
PHOTOS_DIR="/photos"
PENDING_DIR="$BASE_DIR/PhotosPending"
SYNCED_DIR="$BASE_DIR/PhotosSynced"

mkdir -p "$PENDING_DIR" "$SYNCED_DIR"

ALREADY_SYCNED="$BASE_DIR/alreadySynced.txt"
PENDING="$BASE_DIR/PhotosPending.txt"
PHOTOS="$BASE_DIR/Photos.txt"

if [ ! -f "$ALREADY_SYCNED" ]; then
  cat << 'EOF' > "$ALREADY_SYCNED"
*.part
*.tmp
.*
EOF
fi

while true; do
  echo "===== $(date '+%Y-%m-%d %H:%M:%S %Z') ====="
  TIMEOUT_MINUTES=$((RANDOM % 15 + 1))
  TIMEOUT_AT=$(date -d "+${TIMEOUT_MINUTES} minutes" '+%H:%M:%S %Z')
  echo "  Watch   : $PHOTOS_DIR"
  echo "  Timeout : ${TIMEOUT_MINUTES}m (until $TIMEOUT_AT)"
  timeout "${TIMEOUT_MINUTES}m" inotifywait -e modify,create,delete,moved_to,moved_from -r "$PHOTOS_DIR"
  echo "  Next sync in 1m"
  sleep 1m

  ## construct files that are already synced to skip.
  find "$SYNCED_DIR/" -type f | xargs -n 1 -d '\n' basename >> $ALREADY_SYCNED

  # Sort and deduplicate in place
  sort -u -o "$ALREADY_SYCNED" "$ALREADY_SYCNED"

  # copy to Syncthing ignore
  cp $ALREADY_SYCNED "$PENDING_DIR/.stignore"

  ## remove files already synced from Pending.
  while read -r file ; do rm -f "$PENDING_DIR/$file" ; done < $ALREADY_SYCNED

  ## sync files from source; ignore those already synced.
  echo "  Sync    : $PHOTOS_DIR -> $PENDING_DIR"
  nice rsync -avXAh --progress --delete --delete-excluded --bwlimit=15000 --exclude-from $ALREADY_SYCNED "$PHOTOS_DIR"/**/*.* "$PENDING_DIR"/

  ## files in Pending
  find "$PENDING_DIR/" -type f | xargs -n 1 -d '\n' basename > $PENDING
  # Sort and deduplicate in place
  sort -u -o "$PENDING" "$PENDING"

  find "$PHOTOS_DIR/" -type f | xargs -n 1 -d '\n' basename > $PHOTOS
  # Sort and deduplicate in place
  sort -u -o "$PHOTOS" "$PHOTOS"

  echo "  Counts (lists):"
  wc $PHOTOS
  wc $PENDING
  wc $ALREADY_SYCNED
  echo "  Pending (actual): $(find "$PENDING_DIR" -type f | wc -l)"
  echo "  Synced  (actual): $(find "$SYNCED_DIR" -type f | wc -l)"
  echo

done


