#!/bin/sh
# This script updates the git submodule passed as first argument.
# The target ref is read from .gitmodules (branch field).
# If the ref is a tag (not a remote branch), it falls back to a tag checkout.
# Usage: ./gitmodule-update.sh <submodule-path>

set -e
SUBMODULE_PATH=$1
if [ -z "$SUBMODULE_PATH" ]; then
    echo "Usage: $0 <submodule-path>"
    exit 1
fi

REF=$(git config -f .gitmodules "submodule.${SUBMODULE_PATH}.branch")
if [ -z "$REF" ]; then
    echo "No branch configured for submodule '$SUBMODULE_PATH' in .gitmodules"
    exit 1
fi

echo "Updating submodule at '$SUBMODULE_PATH' to ref '$REF'"

git submodule set-branch --branch "$REF" "$SUBMODULE_PATH"
if ! git submodule update --remote "$SUBMODULE_PATH" 2>/dev/null; then
    echo "Ref '$REF' is not a remote branch, trying as tag..."
    (cd "$SUBMODULE_PATH" && git fetch --tags && git checkout "$REF")
fi
