#!/usr/bin/env python3
"""A visual editor for the world (tools/world/world.json), in your browser.

  python3 tools/world_editor.py            # opens http://127.0.0.1:8765
  python3 tools/world_editor.py --port 9000 --no-browser

Rooms are boxes on the world grid (world cells, about a quarter of a screen
each), drawn with their text maps stretched to fit. Drag a room to move it,
its corner handle (once selected) to resize its box; both snap to cells.
Drag empty space to pan, scroll to zoom. Portals (the openings in rooms'
edges) sit on the box edges; each link is a line between two of them: green
links by itself to the next room that way, blue dashed is a link set by
hand, and a red portal leads nowhere. Click a portal to see where it goes
and link it somewhere else.
Save writes tools/world/world.json and rebuilds data/world.json (as
`python3 tools/world.py build` does). Only Python's standard library is used.
"""
import argparse
import json
import os
import sys
import threading
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import world  # noqa: E402

PAGE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "world_editor.html")


def state(source):
    rooms, problems = world.resolve(source)
    return {"source": source, "resolved": rooms, "problems": problems, "zones": world.ZONES}


def maps():
    out = {}
    for rid in world.map_ids():
        rows = world.load_map(rid)
        out[rid] = {"rows": rows, "portals": world.find_portals(rows)}
    return out


def save(source):
    """Writes the source (tidily: one room or link a line) and rebuilds."""
    lines = ['{', '  "rooms": {']
    rooms = sorted(source.get("rooms", {}).items())
    for i, (rid, info) in enumerate(rooms):
        entry = {"zone": info.get("zone", ""), "pos": [int(info["pos"][0]), int(info["pos"][1])]}
        if info.get("size"):
            entry["size"] = [int(info["size"][0]), int(info["size"][1])]
        if info.get("name"):
            entry["name"] = str(info["name"])
        lines.append('    %s: %s%s' % (json.dumps(rid), json.dumps(entry), "," if i < len(rooms) - 1 else ""))
    lines.append('  },')
    lines.append('  "links": [')
    links = source.get("links", [])
    for i, pair in enumerate(links):
        lines.append('    %s%s' % (json.dumps(list(pair)), "," if i < len(links) - 1 else ""))
    lines.append('  ]')
    lines.append('}')
    os.makedirs(os.path.dirname(world.SOURCE), exist_ok=True)
    with open(world.SOURCE, "w") as f:
        f.write("\n".join(lines) + "\n")
    world.build()


class Handler(BaseHTTPRequestHandler):
    def _send(self, code, body, kind="application/json"):
        data = body if isinstance(body, bytes) else json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def _body(self):
        n = int(self.headers.get("Content-Length", 0))
        return json.loads(self.rfile.read(n) or b"{}")

    def do_GET(self):
        if self.path in ("/", "/index.html"):
            with open(PAGE, "rb") as f:
                self._send(200, f.read(), "text/html; charset=utf-8")
        elif self.path == "/api/state":
            s = state(world.load_source())
            s["maps"] = maps()
            self._send(200, s)
        else:
            self._send(404, {"error": "not found"})

    def do_POST(self):
        try:
            source = self._body()
            if self.path == "/api/resolve":
                self._send(200, state(source))
            elif self.path == "/api/save":
                save(source)
                s = state(world.load_source())
                s["saved"] = True
                self._send(200, s)
            else:
                self._send(404, {"error": "not found"})
        except Exception as e:  # report it to the page rather than drop the connection
            self._send(500, {"error": str(e)})

    def log_message(self, fmt, *args):
        pass  # quiet


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--port", type=int, default=8765)
    ap.add_argument("--no-browser", action="store_true")
    args = ap.parse_args()
    server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    url = "http://127.0.0.1:%d/" % args.port
    print("World editor at %s (Ctrl+C to stop)" % url)
    if not args.no_browser:
        threading.Timer(0.5, lambda: webbrowser.open(url)).start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
