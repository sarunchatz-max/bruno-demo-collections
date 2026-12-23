# bruno-demo-collections

Central Bruno collection. One folder per service; shared `environments/`.

Convention: the `.bru` file name (without `.bru`) equals the OpenAPI `operationId`, e.g. `delete_account.bru`. `meta { name: ... }` is only the display name in Bruno and can be any readable text.
Service repos run `ci/check-bruno-coverage.sh` against this repo in their PR pipeline.
