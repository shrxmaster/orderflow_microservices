#!/usr/bin/env bash
# Creates a demo product in the catalog so the storefront is not empty.
# Usage: ./scripts/seed_products.sh   (the core stack must already be running)
set -euo pipefail

cd "$(dirname "$0")/../infra"

docker compose --env-file .env.core -f docker-compose.core.yml exec -T catalog-service python - <<'PY'
import json
import urllib.request

payload = {
    "name": "Test mug",
    "description": "Demo product for checking the catalog and checkout",
    "price": 29,
    "image": "https://images.unsplash.com/photo-1514228742587-6b1558fef93a?auto=format&fit=crop&w=900&q=80",
    "category": "Demo",
}

request = urllib.request.Request(
    "http://127.0.0.1:8000/products",
    data=json.dumps(payload).encode("utf-8"),
    headers={"Content-Type": "application/json"},
    method="POST",
)

with urllib.request.urlopen(request) as response:
    print(response.status)
    print(response.read().decode("utf-8"))
PY
