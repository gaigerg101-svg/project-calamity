#!/bin/sh
# Run 57 lane D: upload local PNGs to PixelLab (the URL from get_upload_url, kept in the scratchpad file d_upurl.txt); prints "<file> <ref>"
U=$(cat /c/Users/gaige/AppData/Local/Temp/claude/521cbeb8334c65a5/12260632-c3ca-4246-9336-c93517ded6ba/scratchpad/d_upurl.txt)
for f in "$@"; do printf "%s " "$f"; curl -sS -F "file=@$f" "$U" | python -c "import sys,json; print(json.load(sys.stdin).get('ref','ERR'))"; done
