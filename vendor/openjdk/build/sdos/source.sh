#!/bin/bash
# source.sh FOLDER FEATURE [VERSION]: prints the folder with the source of OpenJDK FEATURE (21 or 25).
#
# The sources lie in FOLDER/jdk-<version>:
#   VERSION     this one (21.0.13.1+2, or 21.0.13 for the build that was released),
#               downloaded if it is not there
#   no VERSION  the newest that is there; if there is none, the newest release is downloaded
# They come from OpenJDK's own repositories, without the tests. git checks every file it receives.
set -e
folder=$1 feature=$2 wanted=${3#jdk-}
url=https://github.com/openjdk/jdk${feature}u.git
# The releases that were tested with SDOS: their tags must still name the same source.
declare -A tested=([21.0.13.1+2]=7a7090bd432d6e8b4e6106593957513a84e7add4 [25.0.5.1+2]=d748fac9683a445a8d76c40f132a83604df82efb)
fail() { echo "OpenJDK: $*" >&2; exit 1; }
ready() { # PATTERN: the newest complete source with this name
  local f; for f in "$folder"/jdk-$1; do [ ! -e "$f/ready" ] || echo "$f"; done | sort -V | tail -n 1
}

case $wanted in
  '') found=$(ready "$feature.*");;
  *[!0-9.+]*) fail "$wanted is not a version, use one like 21.0.13.1+2";;
  "$feature".*+*) found=$(ready "$wanted");;
  "$feature".*) found=$(ready "$wanted+*");;
  *) fail "version $wanted does not belong to Java $feature";;
esac
if [ -n "$found" ]; then echo "$found"; exit; fi

command -v git > /dev/null || fail "needs git to download the source"
export GIT_TERMINAL_PROMPT=0
# Each line: COMMIT NAME. A release has a second tag, jdk-<version>-ga, for the same commit as its last build.
tags=$(git ls-remote --tags "$url" "jdk-$feature.*" | sed -n 's#\trefs/tags/jdk-\(.*\)^{}$# \1#p') || fail "cannot reach $url"
[ -n "$tags" ] || fail "cannot reach $url"
version=$wanted
case $wanted in *+*) ;; *)
  release=${wanted:-$(echo "$tags" | sed -n 's/^[^ ]* \([0-9.]*\)-ga$/\1/p' | sort -V | tail -n 1)}
  commit=$(echo "$tags" | awk -v n="$release-ga" '$2 == n {print $1}')
  version=$(echo "$tags" | awk -v c="$commit" -v n="$release+" 'c != "" && $1 == c && index($2, n) == 1 {print $2}' | sort -V | tail -n 1);;
esac
commit=$(echo "$tags" | awk -v n="$version" 'n != "" && $2 == n {print $1}')
[ -n "$commit" ] || fail "there is no release $wanted of Java $feature at $url"
[ "${tested[$version]:-$commit}" = "$commit" ] || fail "the tag jdk-$version is not the source that was tested"

echo "Downloading the source of OpenJDK $version (about 1 minute or more)..." >&2
mkdir -p "$folder"; new=$(mktemp -d "$folder/.new-XXXXXX"); trap 'rm -rf "$new"' EXIT
{ git clone -q --no-checkout --depth 1 --filter=blob:none --branch "jdk-$version" "$url" "$new" &&
  git -C "$new" sparse-checkout set --no-cone '/*' '!/test/' &&
  git -C "$new" -c core.autocrlf=false checkout -q "$commit"; } >&2 || fail "the download of jdk-$version failed"
rm -rf "$new/.git" "$folder/jdk-$version"; touch "$new/ready"; chmod 755 "$new"
mv "$new" "$folder/jdk-$version"; echo "$folder/jdk-$version"
