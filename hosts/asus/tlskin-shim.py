#!/usr/bin/env python3
"""Minimal authlib-injector API for SkinRestorer backed by TLauncher.

SkinRestorer's username-url provider can fetch a TLauncher PNG, but it always
lets MineSkin pick the classic arm model. TLauncher's profile endpoint also
reports the model (slim/classic), so this tiny loopback API exposes that
profile in the authlib-injector format SkinRestorer understands. SkinRestorer
then re-signs the image through MineSkin while preserving the arm model.

Only listens on 127.0.0.1 and has no mutable state; the UUID is just the
username bytes encoded as 32 hex digits, so the profile endpoint does not need
to remember earlier lookups.
"""

import base64
import hashlib
import json
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HOST = "127.0.0.1"
PORT = 25566

PROFILE_URL = "https://auth.tlauncher.org/skin/profile/texture/login/{name}"
TIMEOUT = 12
CACHE_TTL = 2.0
USER_AGENT = "minecraft-tlskin-shim/1.0"

_cache = {}
_cache_lock = threading.Lock()


def log(message):
    print(message, file=sys.stderr, flush=True)


def username_to_uuid_hex(username):
    raw = username.encode("utf-8")[:16]
    return raw.ljust(16, b"\x00").hex()


def uuid_hex_to_username(value):
    try:
        raw = bytes.fromhex(value)
    except ValueError:
        return None
    if len(raw) != 16:
        return None
    name = raw.split(b"\x00", 1)[0].decode("utf-8", "ignore")
    return name or None


def http_get(url, timeout=TIMEOUT):
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=timeout) as response:
        if response.status != 200:
            raise urllib.error.HTTPError(
                url, response.status, response.reason, response.headers, None
            )
        return response.read()


def fetch_tlauncher(name):
    profile_url = PROFILE_URL.format(name=urllib.parse.quote(name, safe=""))
    try:
        profile = json.loads(http_get(profile_url).decode("utf-8", "replace"))
    except Exception as exc:  # network/HTTP/JSON failures
        log(f"tlskin-shim: profile lookup failed for {name!r}: {exc}")
        return None

    skin = profile.get("SKIN") if isinstance(profile, dict) else None
    if not isinstance(skin, dict) or not isinstance(skin.get("url"), str):
        return None

    skin_url = skin["url"]
    if skin_url.startswith("http://"):
        skin_url = "https://" + skin_url[len("http://") :]

    metadata = skin.get("metadata")
    model = (
        "slim"
        if isinstance(metadata, dict)
        and str(metadata.get("model", "")).lower() == "slim"
        else "classic"
    )

    try:
        png = http_get(skin_url)
    except Exception as exc:
        log(f"tlskin-shim: skin download failed for {name!r}: {exc}")
        return None

    if not png.startswith(b"\x89PNG\r\n\x1a\n"):
        log(f"tlskin-shim: skin for {name!r} is not a PNG")
        return None

    return {
        "name": name,
        "uuid": username_to_uuid_hex(name),
        "skin_url": skin_url,
        "model": model,
        "hash": hashlib.sha256(png).hexdigest(),
    }


def get_tlauncher(name):
    key = name.lower()
    now = time.monotonic()
    with _cache_lock:
        entry = _cache.get(key)
        if entry is not None and now - entry[0] < CACHE_TTL:
            return entry[1]

    data = fetch_tlauncher(name)
    with _cache_lock:
        _cache[key] = (time.monotonic(), data)
        if len(_cache) > 512:
            cutoff = time.monotonic() - CACHE_TTL
            for cache_key in [k for k, (ts, _) in _cache.items() if ts < cutoff]:
                _cache.pop(cache_key, None)
    return data


def make_profile(data):
    skin = {"url": data["skin_url"]}
    if data["model"] == "slim":
        skin["metadata"] = {"model": "slim"}

    texture_document = {
        # Derived from the image hash so a changed skin invalidates SkinRestorer's
        # per-property signature cache, while an unchanged skin stays cached.
        "timestamp": int(data["hash"][:12], 16),
        "profileId": data["uuid"],
        "profileName": data["name"],
        "skinHash": data["hash"],
        "textures": {"SKIN": skin},
    }
    value = base64.b64encode(
        json.dumps(texture_document, separators=(",", ":")).encode("utf-8")
    ).decode("ascii")

    return {
        "id": data["uuid"],
        "name": data["name"],
        "properties": [{"name": "textures", "value": value, "signature": ""}],
    }


class Handler(BaseHTTPRequestHandler):
    server_version = "tlskin-shim/1.0"

    def log_message(self, fmt, *args):
        pass

    def send_json(self, status, payload):
        body = json.dumps(payload, separators=(",", ":")).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        path = urllib.parse.urlsplit(self.path).path
        if path in ("", "/"):
            self.send_json(
                200,
                {
                    "meta": {"serverName": "TLauncher skin bridge"},
                    "skinDomains": ["auth.tlauncher.org"],
                },
            )
            return

        prefix = "/sessionserver/session/minecraft/profile/"
        if path.startswith(prefix):
            name = uuid_hex_to_username(path[len(prefix) :].strip("/"))
            if name is None:
                self.send_json(404, {"error": "unknown profile"})
                return
            data = get_tlauncher(name)
            if data is None:
                self.send_json(404, {"error": "no TLauncher skin"})
                return
            self.send_json(200, make_profile(data))
            return

        self.send_json(404, {"error": "not found"})

    def do_POST(self):
        path = urllib.parse.urlsplit(self.path).path
        if path != "/api/profiles/minecraft":
            self.send_json(404, {"error": "not found"})
            return

        try:
            length = int(self.headers.get("Content-Length", "0"))
            if length <= 0 or length > 65536:
                raise ValueError("invalid content length")
            names = json.loads(self.rfile.read(length).decode("utf-8"))
            if not isinstance(names, list):
                raise ValueError("expected a JSON list")
        except Exception:
            self.send_json(400, {"error": "bad request"})
            return

        profiles = []
        for name in names[:16]:
            if not isinstance(name, str) or not name:
                continue
            data = get_tlauncher(name)
            if data is not None:
                profiles.append({"id": data["uuid"], "name": data["name"]})

        self.send_json(200, profiles)


def main():
    server = ThreadingHTTPServer((HOST, PORT), Handler)
    log(f"tlskin-shim listening on {HOST}:{PORT}")
    server.serve_forever()


if __name__ == "__main__":
    main()
