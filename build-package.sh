#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Build the previously validated v1 catalog without compiling or bundling code.
set -euo pipefail
version=${1:?Debian version required}
out=$(realpath -m "${2:?Output directory required}")
cd "$(dirname "$0")"
dpkg --validate-version "$version"
if [[ ! $version =~ ^1\.[0-9]+\.[0-9]+-[1-9][0-9]*$ ]]; then
    echo 'Expected a v1 Debian version such as 1.0.0-1' >&2
    exit 1
fi
shopt -s dotglob nullglob
catalog=messages/en-US.ftl
files=(messages/*)
if [[ ${#files[@]} != 1 || ${files[0]} != "$catalog" || ! -f $catalog || -L $catalog || ! -s $catalog ]]; then
    echo 'Expected only messages/en-US.ftl' >&2
    exit 1
fi
name=rpt-advanced-lang-en-us
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
chmod 0755 "$stage"
install -d "$stage/DEBIAN" "$out"
cat > "$stage/DEBIAN/control" <<CONTROL
Package: $name
Version: $version
Architecture: all
Multi-Arch: foreign
Maintainer: Chris Peterson <cpeter1207@users.noreply.github.com>
Section: hamradio
Priority: optional
Description: US English message catalog for RPT Advanced
 Fluent text, speech and Morse forms for the v1 message contract.
CONTROL
install -D -m 0644 "$catalog" "$stage/usr/share/rpt-advanced/messages/v1/en-US.ftl"
install -D -m 0644 copyright "$stage/usr/share/doc/$name/copyright"
export SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH:-0}
find "$stage" -exec touch -d "@$SOURCE_DATE_EPOCH" {} +
dpkg-deb --root-owner-group -Zxz --build "$stage" "$out/${name}_${version}_all.deb"
