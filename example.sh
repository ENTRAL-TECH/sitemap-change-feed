#!/usr/bin/env bash
# Sitemap Change Feed — runnable example
#
# Usage:
#   export APIFY_TOKEN=your-apify-token
#   ./example.sh [SITEMAP_URL] [SNAPSHOT_KEY]
#
# Defaults:
#   SITEMAP_URL   = https://www.redhat.com/sitemap.xml
#   SNAPSHOT_KEY  = example-$(date +%s)   (fresh key → first run reports all URLs as NEW)
#
# What it does:
#   1. Starts a run of the sitemap-change-feed Actor on Apify
#   2. Waits for the run to finish
#   3. Prints the dataset rows (changed URLs)
#
# Requirements: curl, jq (or python3 for JSON parsing)

set -euo pipefail

ACTOR_ID="1EkYue4MgZLVQRfMB"
SITEMAP_URL="${1:-https://www.redhat.com/sitemap.xml}"
SNAPSHOT_KEY="${2:-example-$(date +%s)}"

if [ -z "${APIFY_TOKEN:-}" ]; then
  echo "Error: set APIFY_TOKEN first."
  echo "  export APIFY_TOKEN=your-token"
  echo "Get a free token at https://console.apify.com/settings/integrations"
  exit 1
fi

echo "=== Sitemap Change Feed ==="
echo "Actor:      $ACTOR_ID"
echo "Sitemap:    $SITEMAP_URL"
echo "Snapshot:   $SNAPSHOT_KEY"
echo ""

# 1. Start the run
echo "Starting run..."
RESPONSE=$(curl -s -X POST \
  "https://api.apify.com/v2/acts/${ACTOR_ID}/runs?token=${APIFY_TOKEN}" \
  -H "Content-Type: application/json" \
  -d "{\"targetUrl\": \"${SITEMAP_URL}\", \"snapshotKey\": \"${SNAPSHOT_KEY}\"}")

RUN_ID=$(echo "$RESPONSE" | python3 -c "import sys,json; print(json.load(sys.stdin)['data']['id'])" 2>/dev/null \
  || echo "$RESPONSE" | jq -r '.data.id')
DATASET_ID=$(echo "$RESPONSE" | python3 -c "import sys,json; print(json.load(sys.stdin)['data'].get('defaultDatasetId',''))" 2>/dev/null \
  || echo "$RESPONSE" | jq -r '.data.defaultDatasetId // empty')

echo "Run ID:     $RUN_ID"
echo "Dataset:    ${DATASET_ID:-<assigned after start>}"
echo ""

# 2. Wait for the run to finish
echo "Waiting for the run to finish..."
for i in $(seq 1 60); do
  sleep 3
  STATUS=$(curl -s \
    "https://api.apify.com/v2/acts/${ACTOR_ID}/runs/${RUN_ID}?token=${APIFY_TOKEN}" \
    | python3 -c "import sys,json; print(json.load(sys.stdin)['data']['status'])" 2>/dev/null \
    || curl -s \
    "https://api.apify.com/v2/acts/${ACTOR_ID}/runs/${RUN_ID}?token=${APIFY_TOKEN}" \
    | jq -r '.data.status')

  case "$STATUS" in
    SUCCEEDED|FAILED|ABORTED|TIMED_OUT)
      break
      ;;
  esac
  printf "\r  status: %s (%ds elapsed)" "$STATUS" "$((i * 3))"
done
echo ""
echo "Final status: $STATUS"
echo ""

if [ "$STATUS" != "SUCCEEDED" ]; then
  echo "Run did not succeed. Check the Apify console for details:"
  echo "  https://console.apify.com/actors/${ACTOR_ID}/runs/${RUN_ID}"
  exit 1
fi

# 3. Read and print the dataset
#    If we don't have the dataset ID yet, fetch it from the run detail
if [ -z "$DATASET_ID" ]; then
  DATASET_ID=$(curl -s \
    "https://api.apify.com/v2/acts/${ACTOR_ID}/runs/${RUN_ID}?token=${APIFY_TOKEN}" \
    | python3 -c "import sys,json; print(json.load(sys.stdin)['data'].get('defaultDatasetId',''))" 2>/dev/null \
    || curl -s \
    "https://api.apify.com/v2/acts/${ACTOR_ID}/runs/${RUN_ID}?token=${APIFY_TOKEN}" \
    | jq -r '.data.defaultDatasetId // empty')
fi

echo "=== Changed URLs (dataset rows) ==="
curl -s \
  "https://api.apify.com/v2/datasets/${DATASET_ID}/items?token=${APIFY_TOKEN}&limit=500&clean=true" \
  | python3 -c "
import sys, json
data = json.load(sys.stdin)
items = data.get('data', data) if isinstance(data, dict) else data
if isinstance(items, dict):
    items = items.get('items', [])
print(f'{len(items)} rows')
print()
for item in items:
    status = item.get('status', '?')
    url = item.get('url', '?')
    prev = item.get('previousLastmod')
    curr = item.get('currentLastmod')
    extra = ''
    if status == 'UPDATED':
        extra = f'  lastmod: {prev} -> {curr}'
    print(f'  {status:8s}  {url}{extra}')
" 2>/dev/null \
  || curl -s \
  "https://api.apify.com/v2/datasets/${DATASET_ID}/items?token=${APIFY_TOKEN}&limit=500&clean=true" \
  | jq -r '.data.items[] | "\(.status)  \(.url)"'

echo ""
echo "Done. Run the same command again with the same snapshot key to see only changes."
echo "Console: https://console.apify.com/actors/${ACTOR_ID}/runs/${RUN_ID}"
