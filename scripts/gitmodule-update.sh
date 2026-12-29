#!/bin/sh
# Point a submodule gitlink at a remote ref without cloning the submodule.
#
# Usage: gitmodule-update.sh <submodule-path> [<ref>]
#   <ref> is a tag or branch name. Updatecli appends the source value as last
#   argument. Without <ref>, the branch configured in .gitmodules is followed.
#
# Updatecli shell target contract: print something on stdout only when the
# gitlink changes; honour DRY_RUN. Diagnostics go to stderr.
set -eu

path=${1:?usage: $0 <submodule-path> [<ref>]}
ref=${2:-$(git config -f .gitmodules "submodule.$path.branch")}
url=$(git config -f .gitmodules "submodule.$path.url")

refs=$(git ls-remote "$url" "refs/tags/$ref^{}" "refs/tags/$ref" "refs/heads/$ref")
# Annotated tags: prefer the peeled commit over the tag object.
new=$(printf '%s\n' "$refs" | awk -v peeled="refs/tags/$ref^{}" '$2 == peeled { print $1 }')
[ -n "$new" ] || new=$(printf '%s\n' "$refs" | awk 'NR == 1 { print $1 }')
if [ -z "$new" ]; then
    echo "ref '$ref' not found on $url" >&2
    exit 1
fi

old=$(git rev-parse "HEAD:$path")
if [ "$old" = "$new" ]; then
    echo "$path already at $ref ($new)" >&2
    exit 0
fi

if [ "${DRY_RUN:-false}" != "true" ]; then
    git update-index --cacheinfo "160000,$new,$path"
fi
echo "$path: $old -> $new ($ref)"
