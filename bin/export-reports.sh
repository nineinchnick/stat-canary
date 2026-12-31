#!/usr/bin/env bash
#
# Export Trino SQL analytical reports from sql/ to compact JSON arrays in web/src/data/.

set -euo pipefail

cd "$(dirname -- "${BASH_SOURCE[0]}")/.."
mkdir -p web/src/data

run_export() {
    local sql_file="$1"
    local out_file="$2"
    echo >&2 "[export] $sql_file -> $out_file"
    docker exec -i trino trino --catalog lakehouse --schema canary --output-format JSON < "$sql_file" \
        | jq -c -s '.' > "$out_file"
}

run_export sql/00-meta.sql web/src/data/meta.json
run_export sql/01-regime-shift-scanner.sql web/src/data/regime_scanner.json
run_export sql/02-ai-adoption.sql web/src/data/ai_adoption.json
run_export sql/03-labor-sectors.sql web/src/data/labor_sectors.json
run_export sql/04-seasonal-momentum.sql web/src/data/momentum.json
run_export sql/05-regional-pulse.sql web/src/data/regions.json
run_export sql/06-global-macro.sql web/src/data/global_macro.json
run_export sql/07-divergences.sql web/src/data/divergences.json
run_export sql/08-software-economics.sql web/src/data/software_economics.json
run_export sql/09-labor-micro.sql web/src/data/labor_micro.json
run_export sql/10-physical-spillovers.sql web/src/data/physical_spillovers.json
run_export sql/11-coasean-firm.sql web/src/data/coasean_firm.json

ls -lh web/src/data/*.json
