#!/bin/sh
# Downloads the shop logos listed in logos.txt (key|file name) from Wikimedia, one at a time.
# Usage: sh tools/shops/download.sh <output folder>
out=$1; list=$(dirname "$0")/logos.txt
mkdir -p "$out"
while IFS='|' read -r key file; do
  ext=${file##*.}
  [ -s "$out/$key.$ext" ] && continue
  for site in commons en; do
    path=$(python3 -c 'import sys,hashlib,urllib.parse as u; f=sys.argv[1]; h=hashlib.md5(f.encode()).hexdigest(); print(h[0]+"/"+h[:2]+"/"+u.quote(f))' "$file")
    code=$(curl -s -A "logo-fetch/1.0" -o "$out/tmp" -w '%{http_code}' "https://upload.wikimedia.org/wikipedia/$site/$path")
    echo "$key $site $code"
    if [ "$code" = 429 ]; then echo "Rate limited, stopping. Run again later."; rm -f "$out/tmp"; exit 1; fi
    if [ "$code" = 200 ]; then mv "$out/tmp" "$out/$key.$ext"; break; fi
    sleep 1
  done
  sleep 1
done < "$list"
rm -f "$out/tmp"
