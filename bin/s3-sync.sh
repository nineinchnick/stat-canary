#!/usr/bin/env bash
#
# Sync the local file-based Iceberg metastore and Parquet files (data/metastore/) with S3.
#
# usage: bin/s3-sync.sh pull|push

set -euo pipefail

cd "$(dirname -- "${BASH_SOURCE[0]}")/.."
source bin/versions.env

mode="${1:-}"
bucket="s3://${S3_BUCKET}/iceberg/metastore/"

case "$mode" in
    pull)
        mkdir -p data/metastore
        aws s3 sync "$bucket" data/metastore/ --region "$AWS_REGION" --delete
        ;;
    push)
        if [ ! -d data/metastore ]; then
            echo >&2 "Refusing to push: data/metastore does not exist"
            exit 1
        fi
        aws s3 sync data/metastore/ "$bucket" --region "$AWS_REGION" --delete
        ;;
    *)
        echo >&2 "Usage: $0 pull|push"
        exit 1
        ;;
esac
