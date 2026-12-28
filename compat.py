#!/usr/bin/env python3
"""Replay the final clang link with Focal's libc, keeping Ninja's exact object order."""
from pathlib import Path
import shlex
import subprocess
import os
root=Path(__file__).resolve().parent
base=Path(os.environ["BASE"])
(base/"compat").mkdir(exist_ok=True)
for target in ("ra2-native","yr-native"):
    wd=base/(os.environ.get("YR_BUILD","build") if target=="yr-native" else "build")
    line=subprocess.check_output(["ninja","-t","commands",target],cwd=wd,text=True).splitlines()[-1]
    args=shlex.split(line)
    args=args[args.index(str(base/"bin/armc++"))+1:]
    if "&&" in args: args=args[:args.index("&&")]
    assert args[args.index("-o")+1]==target and "-nostdlib++" in args
    args[args.index("-o")+1]=str(base/"compat"/target)
    subprocess.run(["bash",root/"link-compat",*args],cwd=wd,check=True)
