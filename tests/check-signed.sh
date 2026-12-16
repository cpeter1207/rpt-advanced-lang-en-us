#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Use the same archive, key and private APT lists as install-shared-dependencies.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
chmod 0755 "$work"
mkdir -m 0700 "$work/gnupg"
mkdir "$work/lists"
repository=https://cpeter1207.github.io/USBRadioPlus
curl --fail --location --silent --show-error --retry 3 --retry-all-errors \
    --proto '=https' --proto-redir '=https' \
    "$repository/usbradioplus-archive-keyring.gpg" --output "$work/key.gpg"
fingerprints=$(gpg --homedir "$work/gnupg" --batch --quiet --show-keys --with-colons "$work/key.gpg" |
    awk -F: '$1 == "pub" { primary = 1; next }
        $1 == "fpr" && primary { print $10; primary = 0 }')
test "$fingerprints" = A0D5A79E0F5C45E9E63679950951502BAC795E55
printf 'deb [signed-by=%s] %s trixie main\n' "$work/key.gpg" "$repository" > "$work/sources.list"
options=(-o "Dir::Etc::sourcelist=$work/sources.list" -o Dir::Etc::sourceparts=-
    -o "Dir::State::lists=$work/lists" -o "Dir::Cache=$work"
    -o Acquire::https::No-Cache=true -o APT::Get::AllowUnauthenticated=false)
apt-get "${options[@]}" update
(cd "$work" && apt-get "${options[@]}" download librptadvmedia1)
bash "$(dirname "$0")/package-smoke.sh" "$work"/librptadvmedia1_*.deb
