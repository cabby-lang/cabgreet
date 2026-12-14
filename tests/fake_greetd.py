#!/usr/bin/env python3
# A stand-in for greetd, for Cabgreet's tests: its socket and its messages
# (each JSON, its length before it, four bytes in the computer's order).
# Anyone logs in whose password is "right"; what it's asked, and the
# session it's told to start, are written to LOG, a line each.
#
#   fake_greetd.py SOCKET LOG
import json, os, socket, struct, sys

path, log = sys.argv[1], sys.argv[2]
if os.path.exists(path):
    os.unlink(path)
server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
server.bind(path)
server.listen(4)

def said(line):
    with open(log, "a") as f:
        f.write(line + "\n")

def read_all(conn, n):
    data = b""
    while len(data) < n:
        got = conn.recv(n - len(data))
        if not got:
            return None
        data += got
    return data

while True:
    conn, _ = server.accept()
    who = None
    while True:
        head = read_all(conn, 4)
        if head is None:
            break
        (length,) = struct.unpack("=I", head)
        body = read_all(conn, length)
        if body is None:
            break
        m = json.loads(body)
        kind = m.get("type")
        if kind == "create_session":
            who = m.get("username")
            said("begin " + str(who))
            answer = {"type": "auth_message", "auth_message_type": "secret", "auth_message": "Password:"}
        elif kind == "post_auth_message_response":
            said("answer " + ("right" if m.get("response") == "right" else "wrong"))
            if m.get("response") == "right":
                answer = {"type": "success"}
            else:
                answer = {"type": "error", "error_type": "auth_error", "description": "pam_authenticate failed"}
        elif kind == "start_session":
            said("start " + json.dumps(m.get("cmd")) + " " + json.dumps(m.get("env")))
            answer = {"type": "success"}
        elif kind == "cancel_session":
            said("cancel")
            answer = {"type": "success"}
        else:
            answer = {"type": "error", "error_type": "error", "description": "unknown"}
        out = json.dumps(answer).encode()
        conn.sendall(struct.pack("=I", len(out)) + out)
    conn.close()
