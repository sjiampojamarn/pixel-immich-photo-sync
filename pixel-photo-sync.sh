#!/bin/bash

## folders to work with
## /Photos -- original location
## /PhotosPending -- pending files
## /PhotosSynced -- already synced
## /files -- default location for stats

shopt -s globstar

ALREADY_SYCNED="/files/alreadySynced.txt"
PENDING="/files/PhotosPending.txt"
PHOTOS="/files/Photos.txt"

if [ ! -f "$ALREADY_SYCNED" ]; then
  cat << 'EOF' > "$ALREADY_SYCNED"
*.part
*.tmp
EOF
fi

while true; do
  date
  timeout $((RANDOM % 15 + 1))m inotifywait -e modify,create,delete -r /Photos 
  echo "Waiting for 1m ..."
  sleep 1m

  ## construct files that are already synced to skip.
  find /PhotosSynced/ -type f | xargs -n 1 -d '\n' basename >> $ALREADY_SYCNED

  # Sort and deduplicate in place
  sort -u -o "$ALREADY_SYCNED" "$ALREADY_SYCNED"

  # copy to Syncthing ignore
  cp $ALREADY_SYCNED /PhotosPending/.stignore

  ## remove files already synced from Pending.
  while read -r file ; do rm -f "/PhotosPending/$file" ; done < $ALREADY_SYCNED

  ## sync files from source; ignore those already synced.
  echo "rsync from Photos to Pending"
  nice rsync -avXAh --progress --delete --delete-excluded --bwlimit=15000 --exclude-from $ALREADY_SYCNED /Photos/**/*.* /PhotosPending/

  ## files in Pending
  find /files/PhotosPending/ -type f | xargs -n 1 -d '\n' basename > $PENDING
  # Sort and deduplicate in place
  sort -u -o "$PENDING" "$PENDING"

  find /files/Photos/ -type f | xargs -n 1 -d '\n' basename > $PHOTOS
  # Sort and deduplicate in place
  sort -u -o "$PHOTOS" "$PHOTOS"

  wc $PHOTOS
  wc $PENDING
  wc $ALREADY_SYCNED

done


