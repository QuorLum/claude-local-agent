#!/usr/bin/env python3
"""Qwen TTS via local Voicebox.  qwen_tts.py "text" out.wav [--instruct "..."] --profile NAME [--seed N]"""
import argparse, json, sys, time, urllib.request

import os
B = os.environ.get("VOICEBOX_URL", "http://127.0.0.1:17493")

def call(path, body=None, raw=False):
    req = urllib.request.Request(B + path, json.dumps(body).encode() if body else None,
                                 {"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=600) as r:
        return r.read() if raw else json.load(r)

a = argparse.ArgumentParser()
a.add_argument("text"); a.add_argument("out")
a.add_argument("--profile", required=True); a.add_argument("--instruct")
a.add_argument("--seed", type=int); a.add_argument("--language", default="en")
x = a.parse_args()

p = next(p for p in call("/profiles") if p["name"] == x.profile)
engine = p["default_engine"]
if engine not in ("qwen", "qwen_custom_voice"):
    sys.exit("Only Qwen profiles are allowed")
body = dict(profile_id=p["id"], text=x.text, engine=engine, model_size="1.7B", language=x.language)
if x.instruct: body["instruct"] = x.instruct
if x.seed is not None: body["seed"] = x.seed
gid = call("/generate", body)["id"]
for _ in range(600):
    h = call(f"/history/{gid}")
    if h["status"] == "completed": break
    if h["status"] in ("failed", "cancelled"): sys.exit(f"{h['status']}: {h.get('error')}")
    time.sleep(1)
else:
    sys.exit(f"Timed out; generation {gid}")
open(x.out, "wb").write(call(f"/audio/{gid}", raw=True))
print(x.out, h.get("duration"), "s")
