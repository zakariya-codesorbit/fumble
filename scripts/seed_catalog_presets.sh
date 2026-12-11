#!/usr/bin/env bash
# Seeds / verifies the Wait 2 + Playground preset catalogs in the REAL project.
#
# The seed function only exists under the Functions emulator (it is never
# deployed). The emulator runs it with your `firebase login` credentials, and
# because no Firestore/Storage emulator is started, the Admin SDK writes to the
# live project.
#
#   scripts/seed_catalog_presets.sh seed      # upload assets + create docs
#   scripts/seed_catalog_presets.sh verify    # read-only check of docs + files
#   FORCE=1 scripts/seed_catalog_presets.sh seed   # re-upload and reset metadata
set -euo pipefail

MODE="${1:-verify}"
PROJECT_ID="fumble-2026"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

case "$MODE" in
  seed)
    FORCE_JSON="false"
    [[ "${FORCE:-0}" == "1" ]] && FORCE_JSON="true"
    BODY="{\"mode\":\"seed\",\"confirm\":\"SEED_PRESETS_V1\",\"force\":${FORCE_JSON}}"
    ;;
  verify)
    BODY='{"mode":"verify"}'
    ;;
  *)
    echo "usage: $0 [seed|verify]" >&2
    exit 2
    ;;
esac

cd "$ROOT/functions" && npm run build
cd "$ROOT"

URL="http://127.0.0.1:5001/${PROJECT_ID}/us-central1/seedCatalogPresets"
firebase emulators:exec --only functions --project "$PROJECT_ID" \
  "curl -sS --fail-with-body --max-time 540 -X POST '$URL' -H 'Content-Type: application/json' -d '$BODY'"
