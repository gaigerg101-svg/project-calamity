#!/usr/bin/env python3
"""python tools/r13d_clarity.py <tag> <name> [...]: hero clarity numbers from <tag>_<name>_on/off.png (tools/r13d_measure.py clarity())."""
import sys
import importlib.util
from pathlib import Path
spec = importlib.util.spec_from_file_location("m", Path(__file__).with_name("r13d_measure.py"))
sys.argv, args = [sys.argv[0], "x"], sys.argv[1:]
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
for n in args[1:]:
    print(args[0], n, m.clarity(args[0], n), 'edge', m.edge(args[0], n))
