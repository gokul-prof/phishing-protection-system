"""SSRF and DNS-rebinding protections for active domain/website inspection."""

from __future__ import annotations

import ipaddress
import socket
from dataclasses import dataclass
from urllib.parse import urlsplit

ALLOWED_SCHEMES = {"http", "https"}
ALLOWED_PORTS = {80, 443, 8080, 8443}
BLOCKED_HOST_SUFFIXES = (
    ".local",
    ".localhost",
    ".internal",
    ".arpa",
    ".invalid",
    ".lan",
    ".home",
    ".corp",
)
BLOCKED_EXACT_HOSTS = {
    "localhost",
    "localhost.localdomain",
    "metadata.google.internal",
    "metadata",
    "instance-data",
}


class SSRFBlockedError(ValueError):
    """Raised when a URL targets a forbidden scheme, port, host, or non-public IP."""


@dataclass(frozen=True)
class ValidatedTarget:
    url: str
    scheme: str
    host: str
    port: int
    path_and_query: str
    pinned_ip: str


def is_public_ip(raw_ip: str) -> bool:
    """Return True strictly for globally routable unicast IP addresses."""
    cleaned = raw_ip.split("%", 1)[0].strip()
    try:
        ip = ipaddress.ip_address(cleaned)
    except ValueError:
        return False

    if isinstance(ip, ipaddress.IPv6Address) and ip.ipv4_mapped is not None:
        ip = ip.ipv4_mapped

    if (
        ip.is_private
        or ip.is_loopback
        or ip.is_link_local
        or ip.is_multicast
        or ip.is_reserved
        or ip.is_unspecified
        or not ip.is_global
    ):
        return False

    if isinstance(ip, ipaddress.IPv4Address) and ip in ipaddress.ip_network("100.64.0.0/10"):
        return False

    return True


def _validate_hostname_syntax(host: str) -> None:
    low = host.lower().strip(".")
    if not low or "." not in low:
        try:
            ipaddress.ip_address(low.strip("[]"))
        except ValueError as exc:
            raise SSRFBlockedError("Hostname must be a valid domain or public IP") from exc
        return

    if low in BLOCKED_EXACT_HOSTS or any(low.endswith(sfx) for sfx in BLOCKED_HOST_SUFFIXES):
        raise SSRFBlockedError(f"Internal or reserved hostname '{low}' is blocked")


def resolve_and_pin_target(raw_url: str, resolver=socket.getaddrinfo) -> ValidatedTarget:
    """Validate URL scheme/port/host and pin a resolved public IP to defeat DNS rebinding."""
    url = raw_url.strip()
    if any(ch.isspace() or ord(ch) < 32 for ch in url):
        raise SSRFBlockedError("URL contains control or whitespace characters")

    if "://" not in url:
        url = f"https://{url}"

    parsed = urlsplit(url)
    scheme = parsed.scheme.lower()
    if scheme not in ALLOWED_SCHEMES:
        raise SSRFBlockedError(f"Unsupported URL scheme '{scheme}'")

    if parsed.username or parsed.password:
        raise SSRFBlockedError("Embedded URL credentials are not permitted")

    host = (parsed.hostname or "").lower()
    if not host:
        raise SSRFBlockedError("Missing target hostname")

    _validate_hostname_syntax(host)

    try:
        port = parsed.port or (443 if scheme == "https" else 80)
    except ValueError as exc:
        raise SSRFBlockedError("Invalid port number") from exc

    if port not in ALLOWED_PORTS:
        raise SSRFBlockedError(f"Port {port} is blocked for outbound inspection")

    stripped_ip = host.strip("[]")
    try:
        ip_obj = ipaddress.ip_address(stripped_ip)
    except ValueError:
        ip_obj = None

    if ip_obj is not None:
        if not is_public_ip(str(ip_obj)):
            raise SSRFBlockedError(f"Non-public IP address '{ip_obj}' is blocked (SSRF guard)")
        pinned_ip = str(ip_obj)
    else:
        try:
            infos = resolver(host, port, type=socket.SOCK_STREAM)
        except OSError as exc:
            raise SSRFBlockedError(f"DNS lookup failed for '{host}': {exc}") from exc

        resolved_ips: list[str] = []
        for info in infos:
            addr = info[4][0].split("%", 1)[0]
            if not is_public_ip(addr):
                raise SSRFBlockedError(
                    f"Hostname '{host}' resolved to blocked non-public IP '{addr}'"
                )
            if addr not in resolved_ips:
                resolved_ips.append(addr)

        if not resolved_ips:
            raise SSRFBlockedError(f"No public IP addresses resolved for '{host}'")
        pinned_ip = resolved_ips[0]

    path = parsed.path or "/"
    path_and_query = f"{path}?{parsed.query}" if parsed.query else path
    return ValidatedTarget(
        url=url,
        scheme=scheme,
        host=host,
        port=port,
        path_and_query=path_and_query,
        pinned_ip=pinned_ip,
    )
