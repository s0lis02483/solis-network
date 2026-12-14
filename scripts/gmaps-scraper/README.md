# Google Maps lead scraper

A thin wrapper around the open-source [`gosom/google-maps-scraper`](https://github.com/gosom/google-maps-scraper)
for collecting business leads (name, phone, website, address, rating, and more)
from Google Maps search queries, for use by the solis-network callers.

## Quick start

```bash
# Single query -> CSV at scripts/gmaps-scraper/output/results.csv
scripts/gmaps-scraper/run.sh "coffee shops in Boulder, Colorado"

# Many queries from a file, one per line
scripts/gmaps-scraper/run.sh -f my-queries.txt

# JSON Lines output, deeper scroll, also grab emails from websites
scripts/gmaps-scraper/run.sh -j -d 3 -e "dentists in Austin, Texas"
```

Run `scripts/gmaps-scraper/run.sh -h` for the full option list.

## What you get

The scraper visits Google Maps for each query and writes one row per business.
CSV columns include the business name, category, full address, phone, website,
Google Maps URL, latitude/longitude, review count and average rating, opening
hours, and (with `-e`) any email found on the business website.

## How it works

- `run.sh` clones and compiles the scraper on first use into
  `scripts/gmaps-scraper/.cache/` (gitignored). Compiling needs the Go toolchain;
  the upstream `go.mod` pins Go 1.27.4, and `GOTOOLCHAIN=auto` fetches it
  automatically if your local Go is older.
- It then runs the scraper in CLI mode (no web UI) with low concurrency and a
  3-minute inactivity timeout, which is friendly for small test queries.
- The scraper drives a headless Chromium through Playwright.

## Requirements / network access

This tool fetches data from Google **live**, so the cloud environment's network
policy must allow the hosts it needs. In a "limited" environment you'll see
`request blocked ... 403` errors until these are allowed:

- `cdn.playwright.dev` — one-time download of the headless Chromium build.
- Google's Maps hosts — e.g. `www.google.com`, `maps.google.com`,
  `www.gstatic.com`, `maps.gstatic.com`, `lh3.googleusercontent.com`,
  `consent.google.com`. Google Maps pulls assets from several rotating hosts, so
  the most reliable option for scraping is **unrestricted** egress.

Change this under **Project settings → Cloud environment → the gear beside the
selected environment → Network access** (either raise the access level, or add
the hosts under *Allowed domains* with *Allow package managers* left ticked).

The scraper also pings IP-echo services (icanhazip.com, ifconfig.me, ...) and
sends anonymous analytics to PostHog at startup; these are **not required** and
failing to reach them only prints a harmless warning.

> Note: scraping Google Maps from a datacenter IP can trigger consent pages or
> rate-limiting. For production lead volumes consider the scraper's proxy
> support (`-proxies` / see upstream docs).

## Output location

Results default to `scripts/gmaps-scraper/output/results.csv` (gitignored).
Override with `-o /path/to/file.csv`.
