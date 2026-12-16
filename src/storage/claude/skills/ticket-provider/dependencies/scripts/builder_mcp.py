#!/usr/bin/env python3
"""Call one builder-mcp tool from a script and print its result.

Usage: builder_mcp.py TOOL JSON-ARGUMENTS

Starts builder-mcp over stdio (from PATH, else ~/.toolbox/bin, since a scheduler's PATH
can lack it), runs the MCP handshake, calls TOOL once, and prints the text it returns.
Exit 0: the tool answered; 1: the call failed or the tool reported an error; 2: usage.
ticket.zsh uses it for what bdei cannot reach, such as a Taskei room's workflow steps.
"""

import json
import os
import queue
import shutil
import subprocess
import sys
import threading

TIMEOUT = 120


def server():
    return shutil.which("builder-mcp") or os.path.expanduser("~/.toolbox/bin/builder-mcp")


def call(tool, arguments):
    proc = subprocess.Popen([server()], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                            stderr=subprocess.DEVNULL, text=True)
    lines = queue.Queue()

    def read():
        for line in proc.stdout:
            lines.put(line)

    threading.Thread(target=read, daemon=True).start()

    def send(message):
        proc.stdin.write(json.dumps({"jsonrpc": "2.0", **message}) + "\n")
        proc.stdin.flush()

    def answer(request_id):
        while True:
            try:
                line = lines.get(timeout=TIMEOUT)
            except queue.Empty:
                raise RuntimeError(f"builder-mcp gave no answer in {TIMEOUT}s")
            try:
                message = json.loads(line)
            except ValueError:
                continue
            if message.get("id") == request_id:
                if "error" in message:
                    raise RuntimeError(message["error"].get("message", str(message["error"])))
                return message["result"]

    try:
        send({"id": 1, "method": "initialize", "params": {
            "protocolVersion": "2025-06-18", "capabilities": {},
            "clientInfo": {"name": "ticket-provider", "version": "1"}}})
        answer(1)
        send({"method": "notifications/initialized"})
        send({"id": 2, "method": "tools/call", "params": {"name": tool, "arguments": arguments}})
        return answer(2)
    finally:
        proc.stdin.close()
        proc.terminate()


def main(argv):
    if len(argv) != 3:
        print(__doc__.strip().splitlines()[2], file=sys.stderr)
        return 2
    try:
        result = call(argv[1], json.loads(argv[2]))
    except (OSError, RuntimeError, ValueError) as e:
        print(f"builder_mcp: {argv[1]}: {e}", file=sys.stderr)
        return 1
    text = "\n".join(c.get("text", "") for c in result.get("content", []) if c.get("type") == "text")
    if result.get("isError"):
        print(f"builder_mcp: {argv[1]}: {text}", file=sys.stderr)
        return 1
    print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
