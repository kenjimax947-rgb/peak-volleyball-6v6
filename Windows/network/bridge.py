"""Isolated room transport for the Godot 2.8 client.

Only command-line arguments: ephemeral loopback port and one-use IPC nonce.
Only data crosses this boundary. Godot still owns all seats, rules and physics.
"""
from __future__ import annotations

import asyncio
import contextlib
import struct
import sys
import os
import time
import zlib

if sys.platform == "darwin":
    # -I does not put the script directory on sys.path. Only add this
    # app's packaged, signed directory. Never import from the current dir.
    sys.path.insert(0, os.path.dirname(os.path.realpath(__file__)))

import iroh

from invitation import Listing, MissingRoom, REFRESH, RELAY_HOSTS, TTL, format_code, make_code

ALPN = b"peak-volley/room/2.8"
MAGIC = b"PV28"
MAX_GAME = 4608
MAX_INPUT = 1024
IPC_HEAD = struct.Struct("<IBH")
U16 = struct.Struct("<H")


class RoomError(Exception):
    pass


async def read_frame(reader):
    size, op, peer = IPC_HEAD.unpack(await reader.readexactly(IPC_HEAD.size))
    if not 3 <= size <= MAX_GAME + 3:
        raise ValueError("IPC length")
    return chr(op), peer, await reader.readexactly(size - 3)


async def stop_tasks(tasks):
    for t in tasks:
        t.cancel()
    await asyncio.gather(*tasks, return_exceptions=True)


async def first_done(*jobs):
    tasks = [asyncio.create_task(j) for j in jobs]
    try:
        done, _ = await asyncio.wait(tasks, return_when=asyncio.FIRST_COMPLETED)
        for t in done:
            t.result()
    finally:
        await stop_tasks(tasks)


def unpack_datagram(cur, limit):
    if not cur or len(cur) > 1500:
        raise ValueError("datagram length")
    if cur[0] == 0 and 1 < len(cur) <= limit + 1:
        return cur[1:]
    if cur[0] == 1:
        inflate = zlib.decompressobj()
        payload = inflate.decompress(cur[1:], limit + 1)
        if (inflate.eof and not inflate.unused_data and not inflate.unconsumed_tail
                and 0 < len(payload) <= limit):
            return payload
    raise ValueError("datagram")


class Peer:
    """Exactly one ordered channel and a loss-tolerant snapshot/input channel."""
    def __init__(self, room, uid, co, stream):
        self.room, self.uid, self.co = room, uid, co
        self.tx, self.rx = stream.send(), stream.recv()
        self.queue = asyncio.Queue(maxsize=64)
        self.limit = MAX_INPUT if room.host else MAX_GAME
        self.interval = self.next_update = self.window = 0.0
        self.count = 0
        self.closing = False

    def end(self):
        if not self.closing:
            self.closing = True
            if self.queue.full():
                self.co.close(2, b"backlog")
            else:
                self.queue.put_nowait(None)

    def push(self, data, ordered):
        if self.closing or not data:
            return
        if not ordered:
            now = time.monotonic()
            if now < self.next_update:
                return
            self.next_update = now + self.interval
            # The 1168-byte court can exceed the relay MTU. Compress once per
            # snapshot at the room boundary, never fragment a gameplay state.
            packet = self.room.datagram(data)
            if len(packet) <= (self.co.max_datagram_size() or 0):
                try:
                    self.co.send_datagram(packet)
                    return
                except iroh.IrohError:
                    # A path can change its MTU between checking and sending.
                    pass
            if self.queue.qsize() >= 2:
                return
        if self.queue.full():
            self.end()
        else:
            self.queue.put_nowait(data)

    async def write(self):
        while True:
            try:
                data = await asyncio.wait_for(self.queue.get(), 2.0)
            except TimeoutError:
                data = b""
            if data is None:
                await self.tx.finish()
                # Give rejections and the final room status time to be read.
                with contextlib.suppress(TimeoutError):
                    await asyncio.wait_for(self.tx.stopped(), 2.0)
                return
            await asyncio.wait_for(self.tx.write_all(U16.pack(len(data)) + data), 6)

    def meter(self):
        now = time.monotonic()
        if now - self.window >= 1:
            self.window, self.count = now, 0
        self.count += 1
        if self.count > 240:
            raise ValueError("too many requests")

    async def read(self):
        while True:
            size, = U16.unpack(await asyncio.wait_for(self.rx.read_exact(2), 12))
            self.meter()
            if size > self.limit:
                raise ValueError("packet length")
            if size:
                data = await asyncio.wait_for(self.rx.read_exact(size), 6)
                self.room.notify("M", self.uid, data)

    async def receive_fast(self):
        while True:
            data = await self.co.read_datagram()
            self.meter()
            raw = unpack_datagram(data, self.limit)
            self.room.notify("F", self.uid, raw)

    async def report(self):
        while True:
            selected = next((p for p in self.co.paths() if p.is_selected), None)
            direct = bool(selected and selected.is_ip)
            ping = min(65535, max(0, self.co.rtt()))
            self.interval = .041 if self.room.host and not direct else 0.
            self.room.notify("P", self.uid, struct.pack("<HB", ping, direct))
            await asyncio.sleep(1)

    async def pump(self):
        await first_done(self.read(), self.write(), self.receive_fast(), self.report())


class Room:
    def __init__(self, reader, writer):
        self.reader, self.writer = reader, writer
        self.host = False
        self.endpoint = self.listing = None
        self.peers = {}
        self.guests = set()
        self.last_id = 1
        self.publishing = False
        self.last_data = self.fast = b""

    def notify(self, op, uid=0, data=b""):
        if self.writer.is_closing() or self.writer.transport.get_write_buffer_size() > 512 * 1024:
            raise ConnectionError("IPC disconnected")
        self.writer.write(IPC_HEAD.pack(len(data) + 3, ord(op), uid) + data)

    def datagram(self, data):
        if self.last_data != data:
            self.fast = b"\1" + zlib.compress(data, 1) if len(data) > 256 else b"\0" + data
            self.last_data = data
        return self.fast

    async def commands(self):
        while True:
            op, uid, data = await read_frame(self.reader)
            if op == "Q":
                return
            peer = self.peers.get(uid)
            if peer:
                if op == "K" and self.host:
                    peer.end()
                elif op in ("M", "F"):
                    peer.push(data, op == "M")

    async def connection(self, co):
        uid = 0
        try:
            co.set_max_concurrent_uni_streams(0)
            co.set_max_concurrent_bi_streams(1)
            co.set_receive_window(256 * 1024)
            async with asyncio.timeout(10):
                if self.host:
                    channel = await co.accept_bi()
                    if await channel.recv().read_exact(4) != MAGIC:
                        return
                    self.last_id = self.last_id % 65535 + 1
                    while self.last_id == 1 or self.last_id in self.peers:
                        self.last_id += 1
                    offered = self.last_id
                    await channel.send().write_all(MAGIC + U16.pack(offered))
                    uid = offered
                else:
                    channel = await co.open_bi()
                    await channel.send().write_all(MAGIC)
                    reply = await channel.recv().read_exact(6)
                    offered, = U16.unpack(reply[4:])
                    if reply[:4] != MAGIC or offered < 2:
                        raise RoomError("version")
                    uid = 1
            peer = Peer(self, uid, co, channel)
            self.peers[uid] = peer
            self.notify("C", offered)
            await peer.pump()
        finally:
            co.close(0, b"bye")
            if self.peers.pop(uid, None) is not None:
                self.notify("D", uid)

    async def guest(self, request):
        try:
            async with asyncio.timeout(10):
                co = await (await request.accept()).connect()
            await self.connection(co)
        except (iroh.IrohError, OSError, ValueError, zlib.error, struct.error):
            pass

    async def accept(self):
        while True:
            incoming = await self.endpoint.accept_next()
            if incoming is None:
                raise RoomError("offline")
            # Allow a spare handshake so Godot can explain a full room.
            if len(self.guests) >= 14:
                with contextlib.suppress(iroh.IrohError):
                    await incoming.refuse()
                continue
            t = asyncio.create_task(self.guest(incoming))
            self.guests.add(t)
            t.add_done_callback(self.guests.discard)

    async def register(self):
        for attempt in range(3):
            relay = self.endpoint.addr().relay_url()
            if relay in RELAY_HOSTS:
                encoded = self.listing.encode(str(self.endpoint.id()), relay)
                self.publishing = True
                try:
                    await asyncio.to_thread(self.listing.publish, encoded)
                    return
                except OSError:
                    pass
            if attempt != 2:
                await asyncio.sleep(.55 * (attempt + 1))
        raise RoomError("directory")

    async def renew(self):
        last, warning = time.monotonic(), False
        route = self.endpoint.addr().relay_url()
        while True:
            await asyncio.sleep(5 if not warning else 16)
            if not warning and time.monotonic() - last < REFRESH and self.endpoint.addr().relay_url() == route:
                continue
            try:
                await self.register()
            except RoomError:
                if not warning:
                    self.notify("W", 0, b"retry")
                warning = True
                if time.monotonic() - last > TTL:
                    self.notify("W", 0, b"expired")
            else:
                if warning:
                    self.notify("W", 0, b"ok")
                warning = False
                last, route = time.monotonic(), self.endpoint.addr().relay_url()

    async def find(self, code):
        self.listing = Listing(code)
        for attempt in range(3):
            try:
                return await asyncio.to_thread(self.listing.resolve)
            except MissingRoom as e:
                if str(e) != "not found" or attempt == 2:
                    raise
            except OSError:
                if attempt == 2:
                    raise RoomError("directory")
            await asyncio.sleep(.7 * (attempt + 1))

    async def bind_endpoint(self):
        options = iroh.EndpointOptions(
            preset=iroh.preset_n0(), relay_mode=iroh.RelayMode.custom_from_urls(list(RELAY_HOSTS)),
            alpns=[ALPN] if self.host else None)
        return await iroh.Endpoint.bind(options)

    async def host_endpoint(self):
        # A failed initial route probe can otherwise leave the endpoint waiting
        # for a network change. Retry private, unadvertised endpoints only.
        for n in range(3):
            self.endpoint = await self.bind_endpoint()
            try:
                await asyncio.wait_for(self.endpoint.online(), 9 + n)
                return
            except TimeoutError:
                if n == 2:
                    raise
                self.notify("S", 0, b"retry")
                with contextlib.suppress(TimeoutError, iroh.IrohError):
                    await asyncio.wait_for(self.endpoint.close(), 1.0)
                self.endpoint = None

    async def online(self, code):
        self.notify("S", 0, b"server" if self.host else b"resolve")
        if self.host:
            await self.host_endpoint()
            self.listing = Listing(make_code(self.endpoint.id()))
            self.notify("S", 0, b"publish")
            await self.register()
            self.notify("R", 1, format_code(self.listing.code).encode("ascii"))
            await first_done(self.accept(), self.renew())
        else:
            self.endpoint = await self.bind_endpoint()
            peer, route = await self.find(code)
            self.notify("S", 0, b"dial")
            # The directory supplies a relay route, not private host addresses.
            # iroh probes and migrates to a direct path when one is reachable.
            addr = iroh.EndpointAddr(peer, route, [])
            try:
                co = await asyncio.wait_for(self.endpoint.connect(addr, ALPN), 12)
            except (TimeoutError, iroh.IrohError):
                self.notify("S", 0, b"retry")
                # Only retry before a handshake has assigned a player slot.
                with contextlib.suppress(TimeoutError, iroh.IrohError):
                    await asyncio.wait_for(self.endpoint.close(), 1.0)
                self.endpoint = await self.bind_endpoint()
                co = await asyncio.wait_for(self.endpoint.connect(addr, ALPN), 14)
            await self.connection(co)

    async def shutdown(self):
        await stop_tasks(list(self.guests))
        jobs = []
        if self.endpoint is not None:
            jobs.append(self.endpoint.close())
        if self.host and self.publishing:
            jobs.append(asyncio.to_thread(self.listing.publish, self.listing.encode(None), 2))
        if jobs:
            with contextlib.suppress(TimeoutError):
                await asyncio.wait_for(asyncio.gather(*jobs, return_exceptions=True), 3.5)

    async def run(self, nonce):
        self.notify("A", 0, nonce)
        try:
            op, _, body = await asyncio.wait_for(read_frame(self.reader), 6)
            if op not in ("H", "J"):
                return
            self.host = op == "H"
            await first_done(self.online(body.decode("ascii")), self.commands())
            return
        except asyncio.IncompleteReadError:
            return
        except RoomError as e:
            failure = str(e)
        except MissingRoom:
            failure = "missing"
        except TimeoutError:
            failure = "timeout"
        except (iroh.IrohError, OSError):
            failure = "offline"
        except Exception:
            failure = "bridge"
        with contextlib.suppress(OSError, TimeoutError):
            self.notify("E", 0, failure.encode("ascii"))
            await asyncio.wait_for(self.writer.drain(), 1.0)


async def main(port, nonce):
    iroh.iroh_ffi.uniffi_set_event_loop(asyncio.get_running_loop())
    r, w = await asyncio.wait_for(asyncio.open_connection("127.0.0.1", port), 5)
    room = Room(r, w)
    try:
        await room.run(nonce)
    finally:
        w.close()
        await room.shutdown()


if __name__ == "__main__" and len(sys.argv) == 3:
    with contextlib.suppress(OSError, TimeoutError):
        asyncio.run(main(int(sys.argv[1]), sys.argv[2].encode("ascii")))
