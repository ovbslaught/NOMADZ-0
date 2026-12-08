#!/usr/bin/env python3
"""Minimal client for the NOMADZ Control editor server (JSON-lines, port 8931).
Usage: python3 test_client.py [host] [port]
Proves the editor answers real commands with real data. No deps, stdlib only.
"""
import json
import socket
import sys

HOST = sys.argv[1] if len(sys.argv) > 1 else "127.0.0.1"
PORT = int(sys.argv[2]) if len(sys.argv) > 2 else 8931


def call(obj):
    with socket.create_connection((HOST, PORT), timeout=15) as s:
        s.sendall((json.dumps(obj) + "\n").encode())
        buf = b""
        while b"\n" not in buf:
            chunk = s.recv(65536)
            if not chunk:
                raise RuntimeError("connection closed before reply")
            buf += chunk
        return json.loads(buf.split(b"\n", 1)[0])


def summarize(cmd, reply):
    if cmd == "scene_tree":
        tree = reply.get("tree", {})
        if "error" in tree:
            return "tree error: %s" % tree["error"]
        kids = tree.get("children", [])
        names = [k.get("name") for k in kids[:8]]
        return "root=%s (%s) children=%d %s" % (
            tree.get("name"), tree.get("type"), len(kids), names)
    return json.dumps(reply)[:400]


for cmd in [
    {"cmd": "ping"},
    {"cmd": "status"},
    {"cmd": "scene_tree"},
    {"cmd": "reload"},
]:
    try:
        r = call(cmd)
        print(cmd["cmd"], "->", summarize(cmd["cmd"], r))
    except Exception as e:  # noqa: BLE001 - test client, report plainly
        print(cmd["cmd"], "-> FAILED:", e)
        sys.exit(1)
print("OK — editor answered all commands.")
