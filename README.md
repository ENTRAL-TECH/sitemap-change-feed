# Sitemap Change Feed

A [Apify Actor](https://apify.com/store/PpOb56Wvwr1qcG9aT) that watches a website's sitemap and reports what changed since the last run.

Give it a sitemap URL. Each run downloads the sitemap, compares it with the snapshot saved by the previous run (same `snapshotKey`), and writes **one dataset row per changed URL** with status `added`, `unchanged`, or `removed`. Schedule it hourly or daily and you get a change feed of a website's sitemap — no polling logic, no storage to manage.

**Who it is for:** web agencies and SEO teams that monitor client sitemaps — schedule it per client site and get a change feed (NEW / UPDATED / REMOVED URLs) without writing polling code yourself.

**Price:** $0.001 per result (pay-per-result / PAY_PER_EVENT — you pay per changed URL row, not per run).

**Actor:** [`sitemap-change-feed` v0.7](https://apify.com/store/PpOb56Wvwr1qcG9aT) — Python 3, standard library only, no external dependencies.

> **Note:** The Apify Store listing is live at [apify.com/store/PpOb56Wvwr1qcG9aT](https://apify.com/store/PpOb56Wvwr1qcG9aT).

---

## Input

| Field | Type | Default | What it does |
|---|---|---|---|
| `sitemapUrl` | string, **required** | — | Full URL of a sitemap XML (`<urlset>`) or sitemap index (`<sitemapindex>`; child sitemaps are fetched and merged). |
| `snapshotKey` | string (`A-Z a-z 0-9 _ . -`, max 64) | `sitemap-change-feed-snapshot` | Record name of the snapshot. Runs with the same key are diffed against each other. Use one key per watched sitemap. |
| `stateStoreName` | string | `sitemap-change-feed-state` | Named key-value store in your account that keeps the snapshot between runs. |
| `stateStoreId` | string or null | — | Explicit key-value store id; overrides `stateStoreName`. |

### Example input

```json
{
  "sitemapUrl": "https://www.redhat.com/sitemap.xml",
  "snapshotKey": "redhat"
}
```

## Output

The run's default dataset gets **one row per changed URL**. URLs that did not change are not written. A run with no changes succeeds with 0 rows.

| Field | Type | Meaning |
|---|---|---|
| `url` | string | URL listed in the sitemap (`<loc>`) |
| `status` | `added` / `unchanged` / `removed` | `added` = not in the previous snapshot; `unchanged` = `<lastmod` differs (content updated); `removed` = in the previous snapshot, gone now |
| `previousLastmod` | string or null | `<lastmod>` in the previous snapshot (null for `NEW`) |
| `currentLastmod` | string or null | `<lastmod>` now (null for `REMOVED`) |
| `changefreq` | string or null | `<changefreq>` now (null for `REMOVED`) |
| `priority` | number or null | `<priority>` now (null for `REMOVED`) |

### Example rows

```json
[
  {"url": "https://example.com/page-a", "status": "unchanged", "previousLastmod": "2026-01-01", "currentLastmod": "2026-02-01", "changefreq": null, "priority": null},
  {"url": "https://example.com/page-c", "status": "added", "previousLastmod": null, "currentLastmod": null, "changefreq": null, "priority": null},
  {"url": "https://example.com/page-b", "status": "removed", "previousLastmod": null, "currentLastmod": null, "changefreq": null, "priority": null}
]
```

The snapshot itself (`{"urls": {url: {url, lastmod, changefreq, priority}}}`) is stored as record `<snapshotKey>` in the state store and is overwritten by every successful run.

---

## Quick start

### Option 1: Apify console (no code)

1. Go to [the Actor page](https://apify.com/store/PpOb56Wvwr1qcG9aT) (or search for `sitemap-change-feed-v2` in the Apify console).
2. Click **Run**.
3. Enter your sitemap URL in `sitemapUrl`, pick a `snapshotKey`.
4. After the run finishes, open the **Dataset** tab to see the changed URLs.

### Option 2: Apify API (scriptable)

```bash
# Set your token (free Apify account works)
export APIFY_TOKEN=your-token-here

# Run the Actor on a sitemap — a curl command with a full URL (not truncated), paste as-is
curl -sfL -X POST "https://api.apify.com/v2/actors/PpOb56Wvwr1qcG9aT/runs?token=$APIFY_TOKEN" -H "Content-Type: application/json" -d '{"sitemapUrl": "https://www.redhat.com/sitemap.xml", "snapshotKey": "redhat"}'
```

The response contains a `runId`. Poll the run until it finishes, then read the dataset:

```bash
# Wait for the run (replace RUN_ID)
curl -s "https://api.apify.com/v2/acts/PpOb56Wvwr1qcG9aT/runs/RUN_ID?token=$APIFY_TOKEN"

# Read the dataset rows
curl -s "https://api.apify.com/v2/datasets/DATASET_ID/items?token=$APIFY_TOKEN&limit=100"
```

Or use the ready-made script in this repo:

```bash
chmod +x example.sh
./example.sh https://www.redhat.com/sitemap.xml redhat
```

### Option 3: Apify SDK (Python)

```python
from apify_client import ApifyClient

client = ApifyClient("your-token-here")

# Run the Actor
run = client.actor("PpOb56Wvwr1qcG9aT").call(
    input_data={"sitemapUrl": "https://www.redhat.com/sitemap.xml", "snapshotKey": "redhat"},
    wait_for_finish=True,
)

# Read the dataset
dataset = client.dataset(run["defaultDatasetId"]).list_items()
for item in dataset["items"]:
    print(item["status"], item["url"])
```

---

## Behaviour you should know

- **First run with a new snapshot key reports every URL as `added`** (there is nothing to compare with yet). Later runs report only changes.
- **A run with no changes succeeds with 0 rows.**
- **`unchanged` depends on `<lastmod>`.** A page whose content changed but whose `<lastmod>` did not is not reported.
- **The run fails (status `FAILED`, 0 rows)** when `sitemapUrl` is not reachable or is not sitemap XML — for example a homepage URL, an HTML page, or a gzipped `.xml.gz` sitemap. There is no sitemap auto-discovery.
- Each HTTP request has a fixed 30 s timeout. There is no cap on the number of URLs or child sitemaps; very large sitemap indexes take longer.
- No JavaScript rendering, no login: the sitemap must be publicly downloadable.
- Malformed `<lastmod>` values are passed through as-is, not normalised.
- No webhook or HEAD verification: consume the dataset via the Apify API, integrations, or Apify webhooks on run finish.

---

## Verified runs

This Actor has been tested on the Apify platform with real inputs:

| Run | Input | Result |
|---|---|---|
| `x1ch21MrWOYBgcRk0` | `https://www.redhat.com/sitemap.xml`, fresh snapshot key | **23 rows**, all `added` (first run) |
| `haCv87mh8NorXBi4O` | Reduced sitemap (same snapshot key) | **3 rows**, including `removed` entries |

Both runs used build `hFustHIcV4gXHlOwf` (v0.7) and finished with status `SUCCEEDED`.

The full delivery evidence (inputs, outputs, run IDs) is in [`customer-test.json`](customer-test.json).

---


## Other ENTRAL actors

This Actor is one of four public pay-per-result actors on [entral.tech](https://entral.tech) (all Apify Store, pay-per-result):

| Actor | What it does | Apify Store |
|---|---|---|
| Sitemap Change Feed (this repo) | Watches a sitemap and reports NEW / UPDATED / REMOVED URLs | [apify.com/actors/PpOb56Wvwr1qcG9aT](https://apify.com/actors/PpOb56Wvwr1qcG9aT) |
| Web Scraper | Structured data from any public web page — titles, links, tables, meta | [apify.com/actors/1EkYue4MgZLVQRfMB](https://apify.com/actors/1EkYue4MgZLVQRfMB) |
| Google Maps Extractor | Business listings, reviews and ratings for any search query | [apify.com/actors/U5WjidGzovhKI2Osk](https://apify.com/actors/U5WjidGzovhKI2Osk) |
| LinkedIn Profile Scraper | Public profile data — name, headline, location, connections count | [apify.com/actors/ih4GenaEXJH3BKdYc](https://apify.com/actors/ih4GenaEXJH3BKdYc) |

## License

MIT. Use it, fork it, build on it.
