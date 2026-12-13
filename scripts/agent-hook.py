#!/usr/bin/env python3
"""Translate a local agent hook into a status update. Never forward transcripts or tool inputs."""
import hashlib
import http.client
import json
import os
from pathlib import Path
import sys


def payload(agent, event, status=None):
    states = {"SessionStart": "working", "UserPromptSubmit": "working", "PreToolUse": "working",
              "PermissionRequest": "waiting", "Notification": "waiting", "PostToolUse": "working",
              "Stop": "done", "SessionEnd": "done", "StopFailure": "failed"}
    state = status or states.get(event.get("hook_event_name"))
    if not state:
        return None
    identity = agent + str(event.get("session_id") or event.get("thread_id") or "current")
    return {"id": hashlib.sha256(identity.encode()).hexdigest()[:20], "agent": agent, "status": state}


def main():
    agent = sys.argv[1]
    status = sys.argv[2] if len(sys.argv) > 2 else None
    event = {} if sys.stdin.isatty() else json.loads(sys.stdin.buffer.read(1048576) or b"{}")
    data = payload(agent, event, status)
    if not data:
        return
    if sys.platform == "darwin":
        root = Path.home() / "Library/Application Support"
    elif sys.platform == "win32":
        root = Path(os.environ["APPDATA"])
    else:
        root = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))
    folder = Path(os.environ.get("HALO_DATA_DIR", root / "Halo"))
    token = (folder / "api-token").read_text().strip()
    conn = http.client.HTTPConnection("127.0.0.1", int(os.environ.get("HALO_PORT", "48620")), timeout=2)
    try:
        conn.request("POST", "/v1/agents", json.dumps(data),
                     {"Authorization": "Bearer " + token, "Content-Type": "application/json"})
        conn.getresponse().read()
    finally:
        conn.close()


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, IndexError, AttributeError, http.client.HTTPException):
        pass  # A missing panel must never block the user's client.
