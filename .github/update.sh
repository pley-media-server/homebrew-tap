#!/usr/bin/env bash
# Points Formula/pley.rb at a release of Pley's server.
#
#   .github/update.sh check                         looks for a release the formula hasn't got
#   .github/update.sh write <tag> <version> <sha256>  writes it into the formula
#
# check prints tag=, version= and sha256= for the latest release when it is
# newer than the formula's, or when its file was replaced, and nothing when
# there is nothing to do. It fails unless Pley's Release workflow built the
# file, on GitHub, from the commit the release is tagged on. It needs gh, with
# GH_TOKEN set.
set -euo pipefail
# For validate: only ASCII's digits and letters are in its ranges.
export LC_ALL=C

repo=pley-media-server/pley
formula=$(cd "$(dirname "$0")/.." && pwd)/Formula/pley.rb

fail() {
    echo "update.sh: $*" >&2
    exit 1
}

# What goes into the formula, which is Ruby that people's Macs run: these
# characters and no others.
validate() {
    [[ $1 =~ ^release-[0-9]{4}-[0-9]{2}-[0-9]{2}(\.[0-9]{1,3})?$ ]] || fail "not a release's tag: $1"
    [[ $2 =~ ^[0-9]{1,5}\.[0-9]{1,5}\.[0-9]{1,5}$ ]] || fail "not a version: $2"
    [[ $3 =~ ^[0-9a-f]{64}$ ]] || fail "not a SHA-256: $3"
}

in_formula() {
    sed -nE "s/^  $1 \"(.*)\"\$/\\1/p" "$formula"
}

# Whether version $1 is above version $2.
above() {
    [ "$1" != "$2" ] && [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -n1)" = "$1" ]
}

check() {
    local release tag names name version digest now commit
    release=$(gh api "repos/$repo/releases/latest")
    tag=$(jq -r .tag_name <<< "$release")
    names=$(jq -r '.assets[].name | select(endswith("-macos-arm64.tar.gz"))' <<< "$release")
    [[ $names =~ ^pley-server-([0-9.]+)-macos-arm64\.tar\.gz$ ]] || fail "$tag has no one macOS archive: ${names:-none}"
    name=$names
    version=${BASH_REMATCH[1]}
    digest=$(jq -r --arg name "$name" '.assets[] | select(.name == $name) | .digest' <<< "$release")
    digest=${digest#sha256:}
    validate "$tag" "$version" "$digest"

    now=$(in_formula version)
    if [ "$version" = "$now" ]; then
        [ "$digest" != "$(in_formula sha256)" ] || { echo "The formula has $version, the latest" >&2; return; }
        echo "$version's file was replaced" >&2
    elif ! above "$version" "$now"; then
        fail "the latest release has $version, below the formula's $now"
    fi

    # On its own line, so that a failure ends the script: gh takes an empty
    # --source-digest for none, and checks nothing.
    commit=$(gh api "repos/$repo/commits/tags/$tag" --jq .sha)
    [[ $commit =~ ^[0-9a-f]{40}$ ]] || fail "no commit for the tag $tag"

    # Not local: the trap runs once the function is over.
    work=$(mktemp -d)
    trap 'rm -rf "$work"' EXIT
    gh release download "$tag" --repo "$repo" --pattern "$name" --dir "$work"
    echo "$digest  $work/$name" | shasum -a 256 --check --quiet - >&2 || fail "$name isn't the file GitHub has the digest of"
    gh attestation verify "$work/$name" --repo "$repo" \
        --signer-workflow "$repo/.github/workflows/release.yml" --source-ref refs/heads/master \
        --source-digest "$commit" --deny-self-hosted-runners \
        --format json > "$work/attestation.json" \
        || fail "$name has no attestation from Pley's Release workflow for the commit of $tag"
    # By its name too: an older build, renamed, has an attestation as well.
    jq -e --arg name "$name" --arg digest "$digest" \
        'any(.[].verificationResult.statement.subject[]; .name == $name and .digest.sha256 == $digest)' \
        "$work/attestation.json" > /dev/null || fail "$name was built under another name"
    printf 'tag=%s\nversion=%s\nsha256=%s\n' "$tag" "$version" "$digest"
}

write() {
    local tag=$1 version=$2 sha256=$3 new
    validate "$tag" "$version" "$sha256"
    new=$(sed -E \
        -e "s|^  url \".*\"\$|  url \"https://github.com/$repo/releases/download/$tag/pley-server-$version-macos-arm64.tar.gz\"|" \
        -e "s|^  version \".*\"\$|  version \"$version\"|" \
        -e "s|^  sha256 \".*\"\$|  sha256 \"$sha256\"|" "$formula")
    printf '%s\n' "$new" > "$formula"
    [ "$(in_formula version) $(in_formula sha256)" = "$version $sha256" ] \
        && [[ $(in_formula url) == */"$tag/pley-server-$version-macos-arm64.tar.gz" ]] \
        || fail "the formula has no url, version and sha256 to set"
}

case "${1:-}" in
    check) [ $# -eq 1 ] || fail "check takes nothing"; check ;;
    write) [ $# -eq 4 ] || fail "write takes a tag, a version and a SHA-256"; write "$2" "$3" "$4" ;;
    *) fail "usage: update.sh check | write <tag> <version> <sha256>" ;;
esac
