#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Exercise an unpacked data package with a prebuilt consumer and a private dpkg database.
set -euo pipefail
if (( EUID != 0 )); then
    exec unshare --user --map-root-user bash "$0" "$@"
fi
if (( $# != 1 )); then
    echo "Pass one native librptadvmedia1 Debian package" >&2
    exit 2
fi
provider=$(realpath -e "$1")
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
name=rpt-advanced-lang-en-us
catalog=/usr/share/rpt-advanced/messages/v1/en-US.ftl
root=$work/root
deb=$work/${name}_1.0.0-1_all.deb
installed=$root$catalog
export SOURCE_DATE_EPOCH=1797363408 LC_ALL=C

# Use the exact provider under test, even if another version is already installed.
test "$(dpkg-deb -f "$provider" Package)" = librptadvmedia1
test "$(dpkg-deb -f "$provider" Architecture)" = "$(dpkg --print-architecture)"
dpkg --compare-versions "$(dpkg-deb -f "$provider" Version)" ge 0.1.0~alpha2-1
dpkg-deb -x "$provider" "$work/runtime"
library=$work/runtime/usr/lib/$(dpkg-architecture -qDEB_HOST_MULTIARCH)/librptadvmedia.so.1
test -f "$library"
sha256sum "$provider" "$library"
validate() {
    python3 -I tests/validator.py "$1" "$library"
}

# The release artifact must be reproducible, passive and architecture-independent.
bash build-package.sh 1.0.0-1 "$work"
bash build-package.sh 1.0.0-1 "$work/repeat"
cmp "$deb" "$work/repeat/${deb##*/}"
test "$(dpkg-deb -f "$deb" Package)" = "$name"
test "$(dpkg-deb -f "$deb" Architecture)" = all
test "$(dpkg-deb -f "$deb" Multi-Arch)" = foreign
test "$(dpkg-deb -f "$deb" Version)" = 1.0.0-1
test -z "$(dpkg-deb -f "$deb" Depends)"
dpkg-deb --control "$deb" "$work/control"
test "$(ls -A "$work/control")" = control
dpkg-deb --fsys-tarfile "$deb" | tar -tvf - | awk '
    $2 != "root/root" {exit 1}
    $1 == "drwxr-xr-x" {next}
    $1 != "-rw-r--r--" {exit 1}
    {print $NF}
' | sort > "$work/contents"
printf '%s\n' "./usr/share/doc/$name/copyright" ".$catalog" | diff -u - "$work/contents"

# Model both previous host paths and both administrator override directories.
mkdir -p "$root/var/lib/dpkg"
: > "$root/var/lib/dpkg/status"
for directory in /usr/share/{asterisk/rpt_advanced,rpt-advanced}/messages \
                 /etc/{asterisk/rpt_advanced,rpt_advanced}/messages; do
    mkdir -p "$root$directory"
    printf 'retained %s\n' "$directory" > "$root$directory/en-US.ftl"
    sha256sum "$root$directory/en-US.ftl" >> "$work/retained"
done
install_test_pack() {
    dpkg --root="$root" --log="$work/dpkg.log" --force-bad-path --install "$1"
    test "$(dpkg-query --admindir="$root/var/lib/dpkg" -S "$catalog")" = "$name: $catalog"
    cmp "$2" "$installed"
    cmp copyright "$root/usr/share/doc/$name/copyright"
    sha256sum --quiet -c "$work/retained"
    validate "$installed"
}
install_test_pack "$deb" messages/en-US.ftl
original=$(validate "$installed")

# Adapt the upstream missing-attribute case without depending on the original wording.
reject_catalog() {
    local status=0
    validate "$1" > /dev/null || status=$?
    if (( status != 65 )); then
        echo "Expected a catalog rejection for $1, got exit status $status" >&2
        exit 1
    fi
}
reject_catalog "$work/missing.ftl"
printf '!!!\n' > "$work/malformed.ftl"
reject_catalog "$work/malformed.ftl"
printf '\377' > "$work/invalid-utf8.ftl"
reject_catalog "$work/invalid-utf8.ftl"
sed '/^no-links =$/,/^$/d' "$installed" > "$work/without-id.ftl"
reject_catalog "$work/without-id.ftl"
for form in text tts morse; do
    sed "/^no-links =$/,/^$/{/^[[:space:]]*\\.$form =/d;}" "$installed" > "$work/missing-$form.ftl"
    reject_catalog "$work/missing-$form.ftl"
    sed "/^peer-connected-local =$/,/^$/s/^    \\.$form = .*/    .$form = Connected/" "$installed" > "$work/no-peer-$form.ftl"
    reject_catalog "$work/no-peer-$form.ftl"
done
sed "/^no-links =$/,/^$/s/^    \\.tts = .*/    .tts = { \$missing }/" "$installed" > "$work/unknown.ftl"
reject_catalog "$work/unknown.ftl"
long=$(printf '%0128d' 0)
sed "/^no-links =$/,/^$/s/^    \\.text = .*/    .text = $long/" "$installed" > "$work/too-long.ftl"
reject_catalog "$work/too-long.ftl"
sed "s/$long/${long%?}/" "$work/too-long.ftl" > "$work/limit.ftl"
validate "$work/limit.ftl" > /dev/null

# Change one form at a time with the same library. The other two must stay identical.
cp -R messages build-package.sh copyright "$work/"
for form in text tts morse; do
    wording="Test $form wording"
    sed "/^no-links =$/,/^$/s/^    \\.$form = .*/    .$form = $wording/" messages/en-US.ftl > "$work/messages/en-US.ftl"
    bash "$work/build-package.sh" 1.0.1-1 "$work"
    install_test_pack "$work/${name}_1.0.1-1_all.deb" "$work/messages/en-US.ftl"
    changed=$(validate "$installed")
    jq -e --argjson original "$original" --arg form "$form" --arg wording "$wording" \
        '. != $original and . == ($original | .[$form] = $wording)' <<< "$changed" > /dev/null
    install_test_pack "$deb" messages/en-US.ftl
    test "$(validate "$installed")" = "$original"
done
dpkg --root="$root" --log="$work/dpkg.log" --force-bad-path --purge "$name"
test ! -e "$installed"
sha256sum --quiet -c "$work/retained"
install_test_pack "$deb" messages/en-US.ftl

# Reject an incompatible contract version or second locale in this one-locale repo.
if bash build-package.sh 2.0.0-1 "$work"; then exit 1; fi
cp "$installed" "$work/messages/fr-CA.ftl"
if bash "$work/build-package.sh" 1.0.1-1 "$work"; then exit 1; fi
