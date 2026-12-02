#!/usr/bin/env bash
# Run 60 lane M (M4): every route boss through KILL and SPARE with MUSIC > R60 MUSIC ON, capture-free (--nocap=1), DAMAGE x10, then
# tools/r60m/track_check.py on each walk's music record. Usage: bash tools/r60m/boss_walks.sh [beat ...]  (default: sapheart snow_boss49 wasteland_r57)
# Each walk: proofs/r60/walk_m_<beat>_<choice>_<head>/walk_log.json ; summary: proofs/r60/m/boss_walks.txt
cd "$(dirname "$0")/../.."
export CALAMITY_RUN_DIR=r60 CALAMITY_USER_TAG=calamity-demo-3-r60m CALAMITY_GODOT_SLOT='Local\CalamityGodotR60DSM'
beats=("$@"); [ ${#beats[@]} -eq 0 ] && beats=(sapheart snow_boss49 wasteland_r57)
head=$(git rev-parse --short=8 HEAD)
for b in "${beats[@]}"; do
  for c in killed spared; do
    extra=""; [ "$b" = "cairnspire_r59" ] && extra="--f2.r59_final_boss=on"
    timeout 420 python tools/bots/walkthrough.py --build=m_${b}_${c} --start=$b --choice=$c --nocap=1 --max=240 --timeout=330 --dmg=10 --f2.r60_music=on $extra > /dev/null 2>&1
    w=proofs/r60/walk_m_${b}_${c}_${head}
    echo "== $b $c ($(date +%H:%M))"
    python tools/r60m/track_check.py $w 2>&1 | grep -E "^ +[0-9]|switches|moments|DEFECT"
  done
done
