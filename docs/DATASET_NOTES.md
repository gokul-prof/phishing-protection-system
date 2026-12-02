# Dataset Documentation (Phase 2)

## Sources
| Source | Used for | License / Terms |
|---|---|---|
| Zenodo "Phishing and Legitimate Websites Dataset" (Sekh, A. A. et al., 2026), DOI 10.5281/zenodo.21379702 | Phishing URLs (PhishTank), legitimate URLs (Tranco) | CC BY 4.0 (attribution required) |
| Tranco list (tranco-list.eu) | Domain allowlist (top 100,000) | See Tranco terms of use |
| Kaggle "Malicious URLs Dataset" (sid321axn), file malicious_phish.csv | Benign URLs with paths, filtered by Tranco domains only | Check the Kaggle dataset page for license |

## Cleaning steps
1. Removed duplicate URLs and invalid URLs.
2. Removed scheme (http://, https://) and "www." from all URLs so scheme is not a shortcut.
3. Phishing labels in malicious_phish.csv were NOT used (found mislabeled, e.g. wikipedia, ietf.org).
4. Benign URLs from malicious_phish.csv kept only if registered domain is in Tranco top 100,000.
5. Max 20 URLs per host, then max 300 URLs per registered domain.
6. Legitimate URLs sampled so the share of URLs with a path matches phishing (removes "has path = phishing" shortcut).
7. Classes balanced before the domain cap.

## Split
Domain-wise 80/20 split (GroupShuffleSplit). No domain and no URL appears in both train and test.

## Features (26, URL string only, no website visit)
Lengths, dots, hyphens, digits, subdomain count, TLD length, IP host, "@", special characters,
suspicious keywords, redirect indicator, path segments, entropy.
DNS/WHOIS/HTTPS features are intentionally excluded from the core model.

## Known limitations
- Phishing URLs are from 2026 (PhishTank); some legitimate URLs come from an older dataset.
- Many phishing URLs are on free hosting platforms (weebly, web.app, r2.dev). Capped at 300 per domain.
- Train set has about 60% legitimate and 40% phishing; handle with class weights.
- Model probability is a risk score, not a guarantee of safety.