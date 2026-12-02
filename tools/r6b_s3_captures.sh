#!/bin/bash
# Run 06 lane B session 3: the five proof captures, one after the other, each through the shared capture lock (lane A has priority).
# usage: bash tools/r6b_s3_captures.sh clap glide sword magic move
cd "$(dirname "$0")/.." || exit 1
export CALAMITY_GODOT_SLOT='LocalCalamityGodotLaneB'
LOCK="python C:/Users/gaige/calamity-demo-3/tools/capture_lock.py --who B --"
for w in "$@"; do
  case $w in
    clap)  $LOCK python tools/capture.py --scene res://tools/r6b_s3_proof.tscn --tape tests/tapes/r6/b_clap.json --out proofs/r6/fx/thunderclap_silent --no-gif --extra "--lab=combat --weapon=ferrum --acc=storm_choker --clap=60,150,240" ;;
    glide) $LOCK python tools/capture.py --scene res://tools/r6b_s3_proof.tscn --tape tests/tapes/r6/b_glide.json --out proofs/r6/fx/wings_glide_silent --no-gif --extra "--lab=combat --weapon=ferrum --acc=seraph_wings" ;;
    sword) $LOCK python tools/capture.py --scene res://tools/r6b_s3_proof.tscn --tape tests/tapes/r6/b_sword_sound.json --out proofs/r6/sound/sword_silent --no-gif --extra "--lab=combat --weapon=ferrum" ;;
    magic) $LOCK python tools/capture.py --scene res://tools/r6b_s3_proof.tscn --tape tests/tapes/r6/a_magic.json --out proofs/r6/sound/magic_silent --no-gif --extra "--lab=combat --weapon=arcanum" ;;
    move)  $LOCK python tools/capture.py --scene res://tools/r6b_s3_proof.tscn --tape tests/tapes/r6/b_move_sound.json --out proofs/r6/sound/move_silent --no-gif --extra "--lab=movement --weapon=ferrum --lift=620:150:5920" ;;
  esac
done
