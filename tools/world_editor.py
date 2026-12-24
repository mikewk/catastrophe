#!/usr/bin/env python3
"""A visual editor for the world and its quests, in your browser.

  python3 tools/world_editor.py            # opens http://127.0.0.1:8765
  python3 tools/world_editor.py --port 9000 --no-browser
  python3 tools/world_editor.py --tab quests   # or characters, things, rooms,
                                               # map, simulator
  python3 tools/world_editor.py --world test   # the test world's rooms, quests
                                               # and NPCs, not the story's

World (tools/world/world.json; the test world's is test_world.json beside
it): rooms are boxes on the world grid (world cells, about a quarter of a
screen each), drawn with their text maps stretched to fit. Drag a room to move
it, its corner handle (once selected) to resize its box; both snap to cells.
Drag empty space to pan, scroll to zoom. Portals (the openings in rooms'
edges) sit on the box edges; each link is a line between two of them: green
links by itself to the next room that way, blue dashed is a link set by
hand, and a red portal leads nowhere. Click a portal to see where it goes
and link it somewhere else.
Save writes tools/world/world.json and rebuilds data/world.json (as
`python3 tools/world.py build` does).

The other tabs edit the quests (data/quests.json), the NPCs and what they say
(data/npcs/), and where things are put in the rooms (tools/rooms/*.decor.txt);
see docs/design/npcs-and-quests.md. They have a Save of their own. What's
broken is saved as a draft, which the game leaves out; rooms that change are
baked with Godot ($GODOT, or godot on the PATH).

Only Python's standard library is used. It only answers this computer.
"""
import argparse
import json
import os
import re
import sys
import threading
import urllib.parse
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import quest_files  # noqa: E402
import quest_sim  # noqa: E402
import quests  # noqa: E402
import world  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
PAGE = os.path.join(HERE, "world_editor.html")
TABS = ["world", "quests", "characters", "things", "rooms", "map", "simulator"]
# What the page may ask for, besides itself.
FILES = {"/quest_editor.js": (os.path.join(HERE, "quest_editor.js"), "text/javascript; charset=utf-8"),
         "/quest_editor.css": (os.path.join(HERE, "quest_editor.css"), "text/css; charset=utf-8"),
         "/font.ttf": (os.path.join(world.ROOT, "assets", "fonts", "PressStart2P.ttf"), "font/ttf")}
SAVING = threading.Lock()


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


# --- Quests ---------------------------------------------------------------------------

def quest_state():
    """Everything the quest tabs start from."""
    model, context = quest_files.load_model(), quest_files.load_context()
    rooms = {}
    for room, info in context["rooms"].items():
        rooms[room] = dict(info, rows=world.load_map(room), props=context["decor"][room], enemies=context["enemies"][room])
    keep = {}
    for creature in context["creatures"]:
        for rank in quest_files.RANKS:
            keep["%s %s" % (creature, rank)] = quest_files.keep_off(context["threats"], creature, rank)
    return dict(checked(model), model=model, stamp=quest_files.stamp(), rooms=rooms, unbaked=quest_files.unbaked(model),
                godot=quest_files.godot() is not None,
                lists={"abilities": context["abilities"], "creatures": context["creatures"], "art": context["art"], "states": quests.STATES,
                       "moods": quests.MOODS, "controls": quests.CONTROLS, "breakableArt": context["breakable_art"], "slots": quests.SLOTS, "npcKinds": quests.NPC_KINDS, "ranks": quest_files.RANKS, "moves": quests.MOVES, "cats": quests.CATS, "switches": context["switches"],
                       "replyLetters": quests.REPLY_LETTERS, "keepOff": keep, "flying": quest_files.FLYING})


def checked(model):
    checker = quests.Checker(model, quest_files.load_context())
    checker.run()
    notes = checker.notes()
    if not any(not p["draft"] for p in checker.problems):
        notes += [{"kind": "quest", "id": q, "what": "playing through, it never gets done"} for q in quest_sim.unreachable(model)]
    return {"problems": checker.problems, "notes": notes}


def quest_request(what, body):
    """What the quest tabs ask for. `model` is theirs, saved or not."""
    if what == "bake":
        with SAVING:
            why = quest_files.bake(body["room"]) if body["room"] in world.map_ids() else "no such room"
        return {"why": why, "unbaked": quest_files.unbaked()}
    model = body["model"]
    if what == "check":
        return checked(model)
    if what == "rename":
        return {"model": quest_files.rename(model, body["kind"], body["id"], body["new"])}
    if what == "uses":
        return {"uses": quest_files.uses(model, body["kind"], body["id"])}
    if what == "delete":
        return {"model": quest_files.delete(model, body["kind"], body["id"])}
    if what == "simulate":
        return quest_sim.step(model, body.get("state"), body.get("action"), body.get("drafts", True))
    if what == "plan":
        # What saving this would do: what's broken put aside as drafts, and
        # what can't be.
        drafted, marked, left = quests.draft_broken(model, quest_files.load_context())
        return {"model": drafted, "marked": marked, "left": left, "changed": quest_files.stamp() != body["stamp"]}
    if what == "save":
        with SAVING:
            if quest_files.stamp() != body["stamp"] and not body.get("overwrite"):
                return {"changed": True}
            out = quest_files.save_and_bake(model, body.get("bake", []))
            return dict(out, stamp=quest_files.stamp(), unbaked=quest_files.unbaked())
    return None


def image(path):
    """A picture the page asks for: /art/<name>.png (assets/npcs),
    /pickup/<name>.png, /breakable/<name>.png, or /prop/<zone>/<name>.png (that zone's decoration, or
    any other's), or None."""
    parts = path.strip("/").split("/")
    if not all(re.match(r"^\w+(\.png)?$", p) for p in parts) or not path.endswith(".png"):
        return None
    assets = os.path.join(world.ROOT, "assets")
    if parts[0] == "art":
        tries = [os.path.join(assets, "npcs", *parts[1:])]
    elif parts[0] == "pickup" and len(parts) == 2:
        tries = [os.path.join(assets, "pickups", parts[1])]
    elif parts[0] == "breakable" and len(parts) == 2:
        tries = [os.path.join(assets, "breakables", parts[1])]
    elif parts[0] == "prop" and len(parts) == 3:
        zones = [parts[1]] + [z for z in world.ZONES if z != parts[1]]
        tries = [os.path.join(assets, "tilesets", z, "Props", parts[2]) for z in zones]
    else:
        return None
    return next((p for p in tries if os.path.isfile(p)), None)


class Handler(BaseHTTPRequestHandler):
    def _is_ours(self):
        """Only from this computer, by this name: not another site's page
        sending requests here, or pointing a name of its own at us."""
        host = self.headers.get("Host", "").rsplit(":", 1)[0]
        origin = self.headers.get("Origin")
        return host in ("127.0.0.1", "localhost") and (origin is None or origin == "http://" + self.headers["Host"])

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
        if not self._is_ours():
            return self._send(403, {"error": "only for this computer"})
        path = urllib.parse.urlsplit(self.path).path
        if path == "/api/quests":
            try:
                return self._send(200, quest_state())
            except Exception as e:  # a file that can't be read: say which, on the page
                return self._send(500, {"error": "%s: %s" % (type(e).__name__, e)})
        if path in FILES:
            with open(FILES[path][0], "rb") as f:
                return self._send(200, f.read(), FILES[path][1])
        if path.endswith(".png"):
            found = image(path)
            if found is None:
                return self._send(404, {"error": "not found"})
            with open(found, "rb") as f:
                return self._send(200, f.read(), "image/png")
        if path in ("/", "/index.html"):
            with open(PAGE, "rb") as f:
                self._send(200, f.read(), "text/html; charset=utf-8")
        elif path == "/api/state":
            s = state(world.load_source())
            s["maps"] = maps()
            self._send(200, s)
        else:
            self._send(404, {"error": "not found"})
        return None

    def do_POST(self):
        if not self._is_ours() or not self.headers.get("Content-Type", "").startswith("application/json"):
            return self._send(403, {"error": "only for this computer"})
        try:
            source = self._body()
            if self.path.startswith("/api/quests/"):
                answer = quest_request(self.path.rsplit("/", 1)[1], source)
                return self._send(404 if answer is None else 200, answer or {"error": "not found"})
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
            self._send(500, {"error": str(e) or type(e).__name__})
        return None

    def log_message(self, fmt, *args):
        pass  # quiet


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--port", type=int, default=8765)
    ap.add_argument("--no-browser", action="store_true")
    ap.add_argument("--tab", choices=TABS, default="world")
    ap.add_argument("--world", choices=["story", "test"], default="story", help="which world to edit (taken by world.take_world as it's loaded)")
    args = ap.parse_args()
    server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    url = "http://127.0.0.1:%d/%s" % (args.port, "" if args.tab == "world" else "#" + args.tab)
    print("World editor at %s (Ctrl+C to stop)" % url)
    if not args.no_browser:
        threading.Timer(0.5, lambda: webbrowser.open(url)).start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
