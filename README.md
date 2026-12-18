# bruno-demo-collections

Central Bruno collection. One folder per service; shared `environments/`.

Convention: `meta { name: ... }` in each `.bru` equals the OpenAPI `operationId`.
Service repos run `ci/check-bruno-coverage.sh` against this repo in their PR pipeline.
