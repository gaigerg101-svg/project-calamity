#!/bin/sh
# Run 18 C: fetch a finished PixelLab image job to art/kit/src/<name>.png.  sh tools/r18/pl_fetch.sh <job_id> <name>
cd "$(dirname "$0")/../../art/kit/src" || exit 1
for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
  code=$(curl -s -o "$2.png" -w "%{http_code}" "https://api.pixellab.ai/mcp/images/$1/download")
  [ "$code" = "200" ] && { echo "ok $2"; exit 0; }
  sleep 5
done
echo "failed $2 ($code)"; exit 1
