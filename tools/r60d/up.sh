#!/bin/sh
# Run 60 lane D: upload local PNGs to PixelLab (the URL from get_upload_url, kept in the scratchpad file d_upurl.txt); prints "<file> <ref>"
U=$(cat /c/Users/gaige/AppData/Local/Temp/claude/521cbeb8334c65a5/c41ce033-58a5-427c-bd18-4293484fbf82/scratchpad/d_upurl.txt)
for f in "$@"; do printf "%s " "$f"; curl -sS -F "file=@$f" "$U" | python -c "import sys,json; print(json.load(sys.stdin).get('ref','ERR'))"; done
