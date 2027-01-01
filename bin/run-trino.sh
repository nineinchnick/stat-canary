#!/usr/bin/env bash
#
# Start Trino in a container called trino, listening on port 8080, and wait for it to be ready.
# Always mounts the local file-based Iceberg catalog (lakehouse) and optional OpenAPI catalogs:
#   dbw       - Statistics Poland DBW OpenAPI catalog
#   bdl       - Statistics Poland BDL OpenAPI catalog
#   transtat  - Statistics Poland TranStat OpenAPI catalog
#   eurostat  - Eurostat Statistics JSON-stat 2.0 OpenAPI catalog
#   oecd      - OECD SDMX-JSON OpenAPI catalog
#   ecb       - ECB Data Portal SDMX-JSON OpenAPI catalog
#   nbp       - National Bank of Poland Web API OpenAPI catalog
#   pse       - PSE Raporty Polish Power Grid OpenAPI catalog
#   bls       - US Bureau of Labor Statistics Public API v1 catalog
#   ons       - UK Office for National Statistics Beta API catalog
#   worldbank - World Bank Data360 OpenAPI catalog
#   treasury  - US Treasury Fiscal Data OpenAPI catalog
#   dane      - Poland Open Data Portal (dane.gov.pl) API v1.4 catalog
#
# usage: bin/run-trino.sh [dbw] [bdl] [transtat] [eurostat] [oecd] [ecb] [nbp] [pse] [bls] [ons] [worldbank] [treasury] [dane]

set -euo pipefail

for cmd in curl unzip docker; do
    if ! command -v "$cmd" >/dev/null; then
        echo >&2 "Missing the $cmd command"
        exit 1
    fi
done

cd "$(dirname -- "${BASH_SOURCE[0]}")/.."
source bin/versions.env

CONTAINER_NAME=trino

if docker inspect "$CONTAINER_NAME" >/dev/null 2>&1; then
    echo >&2 "The $CONTAINER_NAME container already exists, remove it with: docker rm -f $CONTAINER_NAME"
    exit 1
fi

function download_plugin() {
    local name=$1
    local version=$2
    if [ ! -d "bin/$name-$version" ]; then
        curl -fLsS -o "bin/$name-$version.zip" "https://github.com/nineinchnick/$name/releases/download/v$version/$name-$version.zip"
        unzip -q "bin/$name-$version.zip" -d bin
        rm "bin/$name-$version.zip"
    fi
}

for dir in hive-cache http-cache http-cache/dbw http-cache/bdl http-cache/transtat http-cache/eurostat http-cache/oecd http-cache/ecb http-cache/nbp http-cache/pse http-cache/bls http-cache/ons http-cache/worldbank http-cache/treasury http-cache/dane data data/metastore; do
    if [ ! -d "$dir" ]; then
        mkdir -p "$dir"
    fi
    if [ -O "$dir" ]; then
        chmod go+w "$dir"
    fi
done
if [ -O data/metastore ]; then
    chmod -R go+rwX data/metastore 2>/dev/null || true
fi
if [ -d data/trino ] && [ -O data/trino ]; then
    chmod -R go+rwX data/trino 2>/dev/null || true
fi

args=(
    -v "$PWD/etc/config.properties:/etc/trino/config.properties:ro"
    -v "$PWD/etc/cache-manager-alluxio.properties:/etc/trino/cache-manager-alluxio.properties:ro"
    -v "$PWD/hive-cache:/opt/hive-cache"
    -v "$PWD/catalog/lakehouse.properties:/etc/trino/catalog/lakehouse.properties:ro"
    -v "$PWD/data:/data"
)

openapi_mounted=0
for catalog in "$@"; do
    case "$catalog" in
        dbw | bdl | transtat | eurostat | oecd | ecb | nbp | pse | bls | ons | worldbank | treasury | dane)
            if [ "$openapi_mounted" -eq 0 ]; then
                download_plugin trino-openapi "$TRINO_OPENAPI_VERSION"
                args+=(
                    -v "$PWD/bin/trino-openapi-$TRINO_OPENAPI_VERSION:/usr/lib/trino/plugin/openapi:ro"
                    -v "$PWD/http-cache:/opt/http-cache"
                )
                openapi_mounted=1
            fi
            args+=(
                -v "$PWD/sync/specs/patched/$catalog.json:/etc/trino/specs/$catalog.json:ro"
                -v "$PWD/catalog/$catalog.properties:/etc/trino/catalog/$catalog.properties:ro"
            )
            ;;
        *)
            echo >&2 "Unknown catalog: $catalog"
            exit 1
            ;;
    esac
done

docker run \
    "${args[@]}" \
    -e GUS_DBW_API_KEY \
    -e GUS_BDL_API_KEY \
    -e GUS_TRANSTAT_API_KEY \
    -p 8080:8080 \
    --name "$CONTAINER_NAME" \
    -d \
    "trinodb/trino:$TRINO_VERSION" >/dev/null

i=0
until status=$(docker inspect "$CONTAINER_NAME" --format "{{json .State.Health.Status }}") && echo "$status" | grep -q '"healthy"'; do
    if [[ $((i++)) -ge 25 ]]; then
        echo >&2 "Too many retries waiting for Trino to start, check: docker logs $CONTAINER_NAME"
        exit 1
    fi
    echo >&2 "Status is: $status, sleeping 5 seconds"
    sleep 5
done

echo >&2 "Trino is ready at trino://localhost:8080/lakehouse/canary"
