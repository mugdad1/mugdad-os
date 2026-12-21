#!/usr/bin/env python3
"""Forward Geyser LAN-discovery replies to Tailscale peers.

Bedrock LAN discovery is broadcast UDP 7551, which Tailscale does not carry.
Geyser answers a discovery request with signed ID_DISCOVERY_RESPONSE packets
(no per-query nonce), so this relay can ask Geyser's own LAN socket for a
fresh reply every cycle and forward the exact bytes to each online
Tailscale peer at UDP 7551. Remote phones then see the server under
Friends > LAN Games.

The forwarded replies are sent from a raw socket with the source spoofed to
<asus tailnet IP>:7551. That matters: a Bedrock client records the response
source endpoint and sends its join signaling there, so the source port must
be 7551 for the join to land on Geyser's wildcard discovery socket (it
cannot bind a second 7551 socket of its own). With the spoofed source, the
whole join (discovery signaling to UDP 7551, game WebRTC on UDP 19134)
flows directly between the phone and Geyser over the tailnet.

The discovery request wire bytes are constant: the packet plaintext is fixed
(short id 0, fixed sender id, zero padding), AES-256-ECB encrypted with
SHA256(LE64(0xDEADBEEF)) key material and HMAC-SHA256 prepended, per
Cloudburst NetherNetConstants. Only the request needs crypto; replies are
forwarded verbatim, so this script needs no AES at runtime. Sending raw
packets needs root; the systemd unit runs as root.
"""

import json
import os
import select
import socket
import struct
import subprocess
import sys
import time

# Encrypted ID_DISCOVERY_REQUEST for sender id 0x52534c41594c414e.
REQUEST_WIRE = bytes.fromhex(
    "57e15722d27be4790e219fc084584e2c166339fa8af92cdc55e37c7fd6639ef5e"
    "38fd54b82d89e4664a5ea5ae6b66eeeff0f8709e13bf6858e2051c321db615e"
)
QUERY_TARGET = sys.argv[1] if len(sys.argv) > 1 else "127.0.0.1"
QUERY_PORT = int(sys.argv[2]) if len(sys.argv) > 2 else 7551
DRY_RUN = os.environ.get("RELAY_DRY_RUN") == "1"
DISCOVERY_PORT = 7551
CYCLE_SECONDS = 1.8
RECV_WINDOW = 0.6
TAILSCALE_BIN = "/run/current-system/sw/bin/tailscale"


def log(msg):
    print(f"lan-relay: {msg}", flush=True)


_last_status_fail_log = 0.0


def tailscale_state():
    """(self IPv4, [online peer IPv4s]) from local tailscaled status."""
    global _last_status_fail_log
    try:
        out = subprocess.run(
            [TAILSCALE_BIN, "status", "--json"],
            capture_output=True, text=True, timeout=10,
        )
        status = json.loads(out.stdout)
    except Exception as e:
        now = time.monotonic()
        if now - _last_status_fail_log > 60:
            _last_status_fail_log = now
            log(f"tailscale status failed: {e}")
        return None, []

    def v4(ips):
        return next((ip for ip in ips if ip.startswith("100.")), None)

    self_ip = v4(status.get("Self", {}).get("TailscaleIPs", []))
    peers = []
    for peer in status.get("Peer", {}).values():
        if not peer.get("Online"):
            continue
        ip = v4(peer.get("TailscaleIPs", []))
        if ip and ip != self_ip:
            peers.append(ip)
    return self_ip, sorted(peers)


def drain(sock):
    sock.setblocking(False)
    try:
        while True:
            sock.recvfrom(4096)
    except BlockingIOError:
        pass
    finally:
        sock.setblocking(True)


def checksum(data):
    if len(data) % 2:
        data += b"\x00"
    total = sum(struct.unpack(f"!{len(data) // 2}H", data))
    total = (total >> 16) + (total & 0xFFFF)
    total += total >> 16
    return (~total) & 0xFFFF


_ident = 0


def send_spoofed(raw, payload, src_ip, dst_ip):
    """Send payload as UDP from src_ip:7551 to dst_ip:7551 via raw socket."""
    global _ident
    _ident = (_ident + 1) & 0xFFFF
    udp_len = 8 + len(payload)
    pseudo = socket.inet_aton(src_ip) + socket.inet_aton(dst_ip)
    pseudo += struct.pack("!BBH", 0, 17, udp_len)
    udp0 = struct.pack("!HHHH", DISCOVERY_PORT, DISCOVERY_PORT, udp_len, 0)
    udp = struct.pack(
        "!HHHH", DISCOVERY_PORT, DISCOVERY_PORT, udp_len,
        checksum(pseudo + udp0 + payload),
    ) + payload
    ip_len = 20 + udp_len
    ip0 = struct.pack("!BBHHHBBH4s4s", 0x45, 0, ip_len, _ident, 0x4000, 64, 17, 0,
                      socket.inet_aton(src_ip), socket.inet_aton(dst_ip))
    ip = struct.pack("!BBHHHBBH4s4s", 0x45, 0, ip_len, _ident, 0x4000, 64, 17,
                     checksum(ip0), socket.inet_aton(src_ip), socket.inet_aton(dst_ip))
    raw.sendto(ip + udp, (dst_ip, DISCOVERY_PORT))


def main():
    query_sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    query_sock.bind(("0.0.0.0", 17551))
    # Diagnostic only: catches joins a stale client sends to the old
    # pre-spoof source port. Real joins now land on Geyser's 7551 socket.
    diag_sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    diag_sock.bind(("0.0.0.0", 17552))
    diag_sock.setblocking(False)
    raw_sock = None
    if not DRY_RUN:
        raw_sock = socket.socket(socket.AF_INET, socket.SOCK_RAW, socket.IPPROTO_UDP)
        raw_sock.setsockopt(socket.IPPROTO_IP, socket.IP_HDRINCL, 1)
    log(f"querying {QUERY_TARGET}:{QUERY_PORT}, dry_run={DRY_RUN}")
    last_state = None

    while True:
        cycle_start = time.monotonic()

        while True:
            ready, _, _ = select.select([diag_sock], [], [], 0)
            if not ready:
                break
            data, addr = diag_sock.recvfrom(4096)
            log(f"incoming on diag socket from {addr} len={len(data)} (dropped)")

        drain(query_sock)
        query_sock.sendto(REQUEST_WIRE, (QUERY_TARGET, QUERY_PORT))
        replies = []
        query_sock.settimeout(RECV_WINDOW)
        deadline = time.monotonic() + RECV_WINDOW
        while len(replies) < 2 and time.monotonic() < deadline:
            try:
                data, _addr = query_sock.recvfrom(4096)
                replies.append(data)
            except socket.timeout:
                break
        query_sock.settimeout(None)

        self_ip, peers = tailscale_state()
        if replies and peers and self_ip:
            for peer in peers:
                for pkt in replies:
                    if DRY_RUN:
                        log(f"would spoof-forward {len(pkt)}B reply {self_ip}:7551 -> {peer}:7551")
                    else:
                        send_spoofed(raw_sock, pkt, self_ip, peer)
        state = (len(replies), self_ip, tuple(peers))
        if state != last_state:
            last_state = state
            log(f"cycle: {len(replies)} replies -> {len(peers)} peers {peers}")

        elapsed = time.monotonic() - cycle_start
        time.sleep(max(0.0, CYCLE_SECONDS - elapsed))


if __name__ == "__main__":
    main()
