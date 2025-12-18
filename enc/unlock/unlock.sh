#!/bin/bash

SCRIPT_DIR="$(dirname "$(readlink -f "$0")")"
KEY_FILE="$SCRIPT_DIR/private_4096.pem"

[[ -f "$KEY_FILE" ]] || { echo "Missing key: $KEY_FILE"; exit 1; }

# Ask passphrase once
echo -n "Enter private key passphrase (if any, ENTER if none): "
read -s PASS
echo

for path in "$@"; do
  find "$path" -type f -name "*.rsa4096" | while read enc; do
    out="${enc%.rsa4096}"

    echo "Decrypting: $enc"

    if openssl pkeyutl \
      -decrypt \
      -inkey "$KEY_FILE" \
      -passin pass:"$PASS" \
      -in "$enc" \
      -out "$out"; then

      shred -u "$enc"
      echo " ✔ Restored -> $out"

    else
      echo " ✖ ERROR decrypting $enc"
    fi
  done
done
