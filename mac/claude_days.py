#!/usr/bin/env python3
"""Thêm "daily" = số lượt Claude Code trả lời mỗi ngày (32 tuần gần nhất) vào JSON mức dùng.
Đọc JSON trên stdin, in JSON đã thêm ra stdout. Nguồn: lịch sử Claude Code ở ~/.claude/projects (chỉ đọc).
Quét toàn bộ mỗi lần (~1 giây với 1 GB lịch sử)."""
import collections
import datetime
import json
import pathlib
import sys

DAYS = 32 * 7


def count_days():
    since = datetime.date.today() - datetime.timedelta(days=DAYS)
    c = collections.Counter()
    for p in pathlib.Path.home().joinpath(".claude/projects").rglob("*.jsonl"):
        try:
            if datetime.date.fromtimestamp(p.stat().st_mtime) < since:
                continue
            with open(p, "rb") as f:
                for line in f:
                    if b'"type":"assistant"' not in line:
                        continue
                    i = line.rfind(b'"timestamp":"')   # khoá timestamp ngoài cùng nằm cuối dòng
                    if i < 0:
                        continue
                    try:
                        ts = datetime.datetime.fromisoformat(line[i + 13:i + 37].decode().replace("Z", "+00:00"))
                    except ValueError:
                        continue
                    d = ts.astimezone().date()
                    if d >= since:
                        c[d.isoformat()] += 1
        except OSError:
            continue
    return dict(sorted(c.items()))


if __name__ == "__main__":
    body = json.load(sys.stdin)
    body["daily"] = count_days()
    json.dump(body, sys.stdout)
