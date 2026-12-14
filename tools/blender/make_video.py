#!/usr/bin/env python3
"""Turns swing_preview.py's rendered frames into one labelled MP4.

usage: python3 tools/blender/make_video.py RENDER_DIR OUT.mp4
Needs ffmpeg and fontconfig (fc-match) on the PATH.
"""

import json
import os
import shutil
import subprocess
import sys


def main():
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    src, out = sys.argv[1], sys.argv[2]
    with open(os.path.join(src, "segments.json")) as fh:
        info = json.load(fh)
    fps = info["fps"]

    seq = os.path.join(src, "seq")
    shutil.rmtree(seq, ignore_errors=True)
    os.makedirs(seq)
    font = subprocess.run(["fc-match", "-f", "%{file}", "Inter:style=Bold"],
                          capture_output=True, text=True, check=True).stdout.strip()

    count = 0
    labels = []
    for seg in info["segments"]:
        start = count
        for frame in range(seg["first"], seg["last"] + 1):
            shutil.copy(os.path.join(src, "frames", "%s_%04d.png" % (seg["name"], frame)),
                        os.path.join(seq, "%05d.png" % count))
            count += 1
        text = seg["label"].replace("\\", "").replace(":", "\\:").replace("'", "")
        labels.append(
            "drawtext=fontfile='%s':text='%s':x=24:y=20:fontsize=26:fontcolor=white"
            ":box=1:boxcolor=black@0.45:boxborderw=10:enable='between(t,%.4f,%.4f)'"
            % (font, text, start / fps, (count - 0.5) / fps))

    subprocess.run([
        "ffmpeg", "-y", "-loglevel", "error", "-framerate", str(fps),
        "-i", os.path.join(seq, "%05d.png"),
        "-vf", ",".join(labels + ["format=yuv420p"]),
        "-c:v", "libx264", "-crf", "18", "-preset", "slow", "-movflags", "+faststart", out,
    ], check=True)
    print("wrote %s (%d frames, %.1f s)" % (out, count, count / fps))


main()
