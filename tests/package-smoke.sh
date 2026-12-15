#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Exercise an unpacked data package with a prebuilt consumer and a private dpkg database.
set -euo pipefail
if (( EUID != 0 )); then
    exec unshare --user --map-root-user bash "$0" "$@"
fi
validator=$(realpath "${1:?Pass the path to the v1 catalog validator}")
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
name=rpt-advanced-lang-en-us
catalog=/usr/share/rpt-advanced/messages/v1/en-US.ftl
root=$work/root
deb=$work/${name}_1.0.0-1_all.deb
installed=$root$catalog
export SOURCE_DATE_EPOCH=1797363408 LC_ALL=C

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
    "$validator" "$installed"
}
install_test_pack "$deb" messages/en-US.ftl
original=$("$validator" "$installed")

# Adapt the upstream missing-attribute case without depending on the original wording.
reject_catalog() {
    if "$validator" "$1" > /dev/null 2>&1; then
        echo "Validator accepted $1" >&2
        exit 1
    fi
}
reject_catalog "$work/missing.ftl"
printf '!!!\n' > "$work/malformed.ftl"
reject_catalog "$work/malformed.ftl"
sed '/^no-links =$/,/^$/d' "$installed" > "$work/without-id.ftl"
reject_catalog "$work/without-id.ftl"
for form in text tts morse; do
    sed "/^no-links =$/,/^$/{/^[[:space:]]*\\.$form =/d;}" "$installed" > "$work/missing-$form.ftl"
    reject_catalog "$work/missing-$form.ftl"
done
sed "/^no-links =$/,/^$/s/^    \\.tts = .*/    .tts = { \$missing }/" "$installed" > "$work/unknown.ftl"
reject_catalog "$work/unknown.ftl"
long=$(printf '%0128d' 0)
sed "/^no-links =$/,/^$/s/^    \\.text = .*/    .text = $long/" "$installed" > "$work/too-long.ftl"
reject_catalog "$work/too-long.ftl"
sed "s/$long/${long%?}/" "$work/too-long.ftl" > "$work/limit.ftl"
"$validator" "$work/limit.ftl" > /dev/null

# Test a content-only upgrade, downgrade, purge and reinstall with the same binary.
cp -R messages build-package.sh copyright "$work/"
sed -i '/^no-links =$/,/^$/s/^    \.tts = .*/    .tts = Test wording changed/' "$work/messages/en-US.ftl"
bash "$work/build-package.sh" 1.0.1-1 "$work"
install_test_pack "$work/${name}_1.0.1-1_all.deb" "$work/messages/en-US.ftl"
test "$("$validator" "$installed")" != "$original"
install_test_pack "$deb" messages/en-US.ftl
test "$("$validator" "$installed")" = "$original"
dpkg --root="$root" --log="$work/dpkg.log" --force-bad-path --purge "$name"
test ! -e "$installed"
sha256sum --quiet -c "$work/retained"
install_test_pack "$deb" messages/en-US.ftl

# Reject an incompatible contract version or second locale in this one-locale repo.
if bash build-package.sh 2.0.0-1 "$work"; then exit 1; fi
cp "$installed" "$work/messages/fr-CA.ftl"
if bash "$work/build-package.sh" 1.0.1-1 "$work"; then exit 1; fi
