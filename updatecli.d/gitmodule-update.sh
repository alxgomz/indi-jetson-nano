#!/bin/sh
# This script updates the git submodule passed as first argument to the ref
# passed as second argument.
# Usage: ./gitmodule-update.sh <submodule-path> <ref>

set -e
SUBMODULE_PATH=$1
REF=$2
if [ -z "$SUBMODULE_PATH" ] || [ -z "$REF" ]; then
    echo "Usage: $0 <submodule-path> <ref>"
    exit 1
fi

update_submodule() {
    local path=$1
    local ref=$2

    echo "Updating submodule at '$path' to ref '$ref'"

    git submodule set-branch --branch "$ref" "$path"
    git submodule update --remote "$path"
}

update_submodule "$SUBMODULE_PATH" "$REF"
