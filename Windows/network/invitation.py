"""Short-lived game invitation records in iroh's DNS address book.

The human-readable code is a shared *locator*, not a transport identity.
Every game endpoint gets a separate random key from iroh. Never send the PIN,
nickname, IPs or match traffic through the rendezvous directory.
"""
from __future__ import annotations

import base64
import hashlib
import struct
import time
import sys
import urllib.error
import urllib.request

import iroh

ALPHABET = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"
ALIAS_URL = "https://dns.iroh.link/pkarr/"
TTL = 240
REFRESH = 85
PREFIX = b"user-data=peak-volley-28:"
RELAY_HOSTS = tuple(url.replace("./", "/") for url in iroh.RelayMode.default_mode().relay_map().urls())


class MissingRoom(Exception):
    pass


def make_code(peer: iroh.EndpointId) -> str:
    # A fresh, random endpoint per room. Bind the locator to that public key
    # so knowing a code does not let someone substitute another host.
    digest = hashlib.sha256(b"peak-volley/room/v28" + peer.to_bytes()).digest()
    value = int.from_bytes(digest[:8], "big") >> 4
    return "".join(ALPHABET[(value >> i) & 31] for i in range(55, -1, -5))


def format_code(code: str) -> str:
    return "-".join(code[i:i+4] for i in range(0,len(code),4))


def canonical(code: str) -> str:
    result = code.upper().strip().replace(" ", "").replace("-", "")
    if len(result) != 12 or any(c not in ALPHABET for c in result):
        raise MissingRoom("invalid code")
    return result


def _z32(raw: bytes) -> str:
    alpha = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"
    little = "ybndrfg8ejkmcpqxot1uwisza345h769"
    return base64.b32encode(raw).decode("ascii").rstrip("=").translate(str.maketrans(alpha, little))


def _signable(ts: int, packet: bytes) -> bytes:
    # BEP44 / Pkarr wire encoding used by iroh-dns.
    return f"3:seqi{ts}e1:v{len(packet)}:".encode("ascii") + packet


class _FixedHost(urllib.request.HTTPRedirectHandler):
    # The directory cannot instruct the game to connect to some other URL.
    def redirect_request(self, *args, **kwargs):
        return None


class Listing:
    def __init__(self, code: str):
        self.code = canonical(code)
        index = hashlib.pbkdf2_hmac(
            "sha256", self.code.encode("ascii"), b"peak-volley/public-room-locator/v28", 120000
        )
        self._locator = iroh.SecretKey.from_bytes(index)
        self.name = _z32(self._locator.public().to_bytes())
        self.url = ALIAS_URL + self.name
        if sys.platform == "darwin":
            # A relocatable macOS Python does not assume a system OpenSSL path.
            import ssl
            import certifi
            context = ssl.create_default_context(cafile=certifi.where())
            self._opener = urllib.request.build_opener(_FixedHost, urllib.request.HTTPSHandler(context=context))
        else:
            self._opener = urllib.request.build_opener(_FixedHost)
        self._latest = 0

    def _packet(self, entry: bytes) -> bytes:
        # One canonical _iroh TXT record, a subset intentionally understood by
        # both ends. No general DNS parser or remote input deserialization.
        value = PREFIX + entry
        return (struct.pack("!6H", 0, 0x8000, 0, 1, 0, 0)
                + b"\x05_iroh\x34" + self.name.encode("ascii") + b"\0"
                + struct.pack("!HHIHB", 16, 1, 30, len(value)+1, len(value)) + value)

    def encode(self, endpoint: str | None, relay: str | None = None) -> bytes:
        if endpoint is None:
            v = b"closed"
        else:
            route = relay if relay in RELAY_HOSTS else ""
            v = (endpoint + "|" + route).encode("ascii")
        dns = self._packet(v)
        stamp = max(time.time_ns() // 1000, self._latest+1)
        self._latest = stamp
        sig = self._locator.sign(_signable(stamp, dns))
        return sig.to_bytes() + struct.pack(">Q", stamp) + dns

    def decode(self, raw: bytes) -> tuple[iroh.EndpointId, str | None]:
        if not 145 < len(raw) <= 520:
            raise MissingRoom("size")
        stamp, = struct.unpack(">Q", raw[64:72])
        dns = raw[72:]
        try:
            key = self._locator.public()
            key.verify(_signable(stamp,dns), iroh.Signature.from_bytes(raw[:64]))
        except (ValueError,iroh.IrohError) as e:
            raise MissingRoom("signature") from e
        if not -90 <= time.time()-stamp/1_000_000 < TTL:
            raise MissingRoom("expired")
        entry = dns.partition(PREFIX)[2]
        if not entry or dns != self._packet(entry) or entry == b"closed":
            raise MissingRoom("inactive")
        public,sep,route = entry.partition(b"|")
        try:
            if len(public)!=64 or not sep:
                raise MissingRoom("bad key")
            peer = iroh.EndpointId.from_string(public.decode("ascii"))
            url = route.decode("ascii")
        except (ValueError, UnicodeError, iroh.IrohError) as e:
            raise MissingRoom("malformed") from e
        if make_code(peer) != self.code or url not in RELAY_HOSTS:
            raise MissingRoom("wrong destination")
        return peer, url

    def publish(self, data: bytes, timeout=6) -> None:
        req = urllib.request.Request(self.url, method="PUT", data=data,
            headers={"Content-Type":"application/x-pkarr-signed-packet","User-Agent":"PeakVolley/2.8"})
        with self._opener.open(req, timeout=timeout) as response:
            if response.status not in (200, 201, 204):
                raise OSError("directory refused record")

    def resolve(self, timeout=6) -> tuple[iroh.EndpointId, str | None]:
        req = urllib.request.Request(self.url, headers={"Cache-Control":"no-cache","User-Agent":"PeakVolley/2.8"})
        try:
            with self._opener.open(req, timeout=timeout) as response:
                data = response.read(521)
        except urllib.error.HTTPError as e:
            if e.code in (400,404,410):
                raise MissingRoom("not found") from e
            raise
        return self.decode(data)
