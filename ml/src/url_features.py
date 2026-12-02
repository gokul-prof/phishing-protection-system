import math
import re
from collections import Counter
from urllib.parse import urlsplit

import tldextract

# Internet illama work aaga (bundled suffix list use pannum)
extractor = tldextract.TLDExtract(suffix_list_urls=())

KEYWORDS = [
    "login", "signin", "verify", "secure", "account", "update", "bank",
    "paypal", "password", "confirm", "webscr", "billing", "wallet", "free",
]
IP_RE = re.compile(r"^\d{1,3}(\.\d{1,3}){3}$")


def normalize(u):
    """http://, https://, www., trailing '/' remove pannum (training-la senja maadhiri)."""
    u = str(u).strip()
    low = u.lower()
    if low.startswith("http://"):
        u = u[7:]
    elif low.startswith("https://"):
        u = u[8:]
    if u.lower().startswith("www."):
        u = u[4:]
    return u.rstrip("/")


def entropy(s):
    if not s:
        return 0.0
    counts = Counter(s)
    n = len(s)
    return -sum((c / n) * math.log2(c / n) for c in counts.values())


def get_host(normalized_url):
    """Host edukkum. Invalid na ValueError varum."""
    return (urlsplit("http://" + normalized_url).hostname or "").lower()


def extract(url):
    """Normalize panna URL-la irundhu 26 features. Website-a open pannaadhu (safe)."""
    p = urlsplit("http://" + url)
    host = (p.hostname or "").lower()
    path = p.path or ""
    query = p.query or ""
    ext = extractor(host)
    sub = ext.subdomain
    low = url.lower()
    digits = sum(ch.isdigit() for ch in url)
    host_digits = sum(ch.isdigit() for ch in host)

    return {
        "url_length": len(url),
        "host_length": len(host),
        "path_length": len(path),
        "query_length": len(query),
        "num_dots": url.count("."),
        "num_hyphens": url.count("-"),
        "num_hyphens_host": host.count("-"),
        "num_underscores": url.count("_"),
        "num_slashes": url.count("/"),
        "num_digits": digits,
        "digit_ratio": digits / len(url) if url else 0,
        "digit_ratio_host": host_digits / len(host) if host else 0,
        "num_subdomains": len(sub.split(".")) if sub else 0,
        "tld_length": len(ext.suffix),
        "has_ip_host": int(bool(IP_RE.match(host))),
        "has_at": int("@" in url),
        "num_question": url.count("?"),
        "num_equals": url.count("="),
        "num_ampersand": url.count("&"),
        "num_percent": url.count("%"),
        "num_special_chars": sum(not ch.isalnum() for ch in url),
        "num_path_segments": len([s for s in path.split("/") if s]),
        "keyword_count": sum(low.count(k) for k in KEYWORDS),
        "has_redirect_indicator": int("//" in path or "http" in (path + query).lower()),
        "entropy_url": entropy(url),
        "entropy_host": entropy(host),
    }