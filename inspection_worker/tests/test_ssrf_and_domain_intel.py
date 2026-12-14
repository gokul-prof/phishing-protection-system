"""Tests for SSRF, DNS rebinding, redirect validation, and domain inspection worker."""

import socket

import pytest
from fastapi.testclient import TestClient

from app.domain_intel import check_redirect_chain, extract_registered_domain
from app.main import app
from app.ssrf_guard import SSRFBlockedError, is_public_ip, resolve_and_pin_target


@pytest.mark.parametrize(
    "ip",
    [
        "127.0.0.1",
        "10.0.0.1",
        "172.16.0.5",
        "192.168.1.1",
        "169.254.169.254",
        "100.64.0.1",
        "0.0.0.0",
        "::1",
        "fe80::1",
        "::ffff:127.0.0.1",
    ],
)
def test_non_public_ips_blocked(ip: str):
    assert is_public_ip(ip) is False
    with pytest.raises(SSRFBlockedError):
        resolve_and_pin_target(f"http://{ip}/login")


def test_internal_hostnames_ports_and_schemes_blocked():
    for bad in [
        "file:///etc/passwd",
        "ftp://example.com/a",
        "http://localhost:8000/api/health",
        "http://metadata.google.internal/computeMetadata/v1/",
        "https://user:pass@example.com/",
        "https://example.com:3306/",
    ]:
        with pytest.raises(SSRFBlockedError):
            resolve_and_pin_target(bad)


def test_dns_rebinding_loopback_blocked():
    def evil_resolver(host, port, type=socket.SOCK_STREAM):
        return [(socket.AF_INET, socket.SOCK_STREAM, 6, "", ("127.0.0.1", port))]

    with pytest.raises(SSRFBlockedError, match="non-public IP"):
        resolve_and_pin_target("https://evil-rebind.example/login", resolver=evil_resolver)


def test_redirect_to_metadata_ip_blocked():
    def fake_dns(host, port, type=socket.SOCK_STREAM):
        if host == "redirector.example":
            return [(socket.AF_INET, socket.SOCK_STREAM, 6, "", ("93.184.216.34", port))]
        return [(socket.AF_INET, socket.SOCK_STREAM, 6, "", ("169.254.169.254", port))]

    def fake_probe(target):
        if target.host == "redirector.example":
            return 302, {"location": "http://169.254.169.254/latest/meta-data/"}
        raise AssertionError("Probe must never connect to metadata IP")

    with pytest.raises(SSRFBlockedError):
        check_redirect_chain("https://redirector.example/", probe=fake_probe, resolver=fake_dns)


def test_registered_domain_and_endpoint_ssrf_guard():
    assert extract_registered_domain("login.bank.co.uk") == "bank.co.uk"
    client = TestClient(app)
    assert client.get("/health").json()["status"] == "success"
    r = client.post("/inspect-domain", json={"url": "http://169.254.169.254/latest/meta-data/"})
    assert r.status_code == 400
