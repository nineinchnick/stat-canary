#!/usr/bin/env bash
#
# Run sync/Sync.java with the Trino JDBC driver (downloaded once into bin/).
# Uses host Java 25 when available, or falls back to running Java inside the trino container.

set -euo pipefail

cd "$(dirname -- "${BASH_SOURCE[0]}")/.."
source bin/versions.env

jar=bin/trino-jdbc-$TRINO_VERSION.jar
if [ ! -f "$jar" ]; then
    curl -fLsS -o "$jar" "https://repo1.maven.org/maven2/io/trino/trino-jdbc/$TRINO_VERSION/trino-jdbc-$TRINO_VERSION.jar"
fi

export SYNC_TRINO_URL="${SYNC_TRINO_URL:-jdbc:trino://localhost:8080}"
export SYNC_STEPS_DIR="${SYNC_STEPS_DIR:-sync/gus}"

if command -v java >/dev/null 2>&1; then
    exec java -cp "$jar" sync/Sync.java "$@"
fi

# Fallback when running locally without a host JDK: run inside the Trino container (ships Java 25)
docker exec -i trino bash -lc 'rm -rf /tmp/sync-work && mkdir -p /tmp/sync-work'

docker cp "$jar" trino:/tmp/sync-work/trino-jdbc.jar
docker cp sync trino:/tmp/sync-work/sync
exec docker exec -i -w /tmp/sync-work \
    -e SYNC_TRINO_URL="${SYNC_TRINO_URL:-jdbc:trino://localhost:8080}" \
    -e SYNC_STEPS_DIR="${SYNC_STEPS_DIR:-sync/gus}" \
    ${SYNC_STEPS:+-e "SYNC_STEPS=$SYNC_STEPS"} \
    ${SYNC_MAX_ITERATIONS:+-e "SYNC_MAX_ITERATIONS=$SYNC_MAX_ITERATIONS"} \
    ${SYNC_MAX_BATCHES:+-e "SYNC_MAX_BATCHES=$SYNC_MAX_BATCHES"} \
    ${SYNC_MAX_RETRIES:+-e "SYNC_MAX_RETRIES=$SYNC_MAX_RETRIES"} \
    ${SYNC_RETRY_DELAY:+-e "SYNC_RETRY_DELAY=$SYNC_RETRY_DELAY"} \
    trino java -cp /tmp/sync-work/trino-jdbc.jar sync/Sync.java "$@"
