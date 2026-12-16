# RPT Advanced US English

`rpt-advanced-lang-en-us` supplies the required US English text, speech and
Morse forms for the v1 message contract. The first release preserves
[the controller catalog at 5751f384](https://github.com/cpeter1207/rpt_advanced/blob/5751f384/messages/en-US.ftl)
byte for byte. The source is licensed under GPL-2.0-or-later. See [COPYING](COPYING).

The package installs `/usr/share/rpt-advanced/messages/v1/en-US.ftl` for
both standalone and Asterisk hosts. Its only other file is Debian copyright
information. Older controllers continue using their original catalogs. A
compatible consumer requires `rpt-advanced-lang-en-us (>= 1.0.0-1)` and
`rpt-advanced-lang-en-us (<< 2~)`. The consumer must validate the baseline
before applying optional translations and administrator overrides from
`/etc/rpt_advanced/messages/` and `/etc/asterisk/rpt_advanced/messages/`.

An APT upgrade leaves the active catalog and services running. After the
host cutover, activate changed wording at the next standalone service start
or Asterisk module unload and load. To reverse a wording change, select the
previous compatible package version and repeat that activation.

## Check a wording change

Edit [messages/en-US.ftl](messages/en-US.ftl). Preserve the required IDs,
`.text`, `.tts` and `.morse` attributes, typed arguments and the 127-byte
limit per rendered form. See the [Fluent decision](https://github.com/cpeter1207/rpt_advanced/blob/5751f384/doc/architecture/decisions/0041-fluent-localized-controller-telemetry.md)
and the [catalog v1 API](https://github.com/cpeter1207/librptadvmedia/blob/v0.1.0-alpha2/include/rptadvmedia/rptadvmedia_catalog.h).
The test calls the prebuilt library's `from_sources` function with the
candidate as the only English baseline. Installed catalogs and administrator
overrides cannot fill in a missing form.

The native Debian 13 amd64 and arm64 pull-request jobs download
`librptadvmedia1 (>= 0.1.0~alpha2-1)` from the signed project APT archive.
In a disposable Debian 13 quality container, run the same check with

```sh
bash tests/check-signed.sh
```

To test a previously verified native runtime package offline, run

```sh
bash tests/package-smoke.sh /path/to/librptadvmedia1_0.1.0~alpha2-1_amd64.deb
```

The test extracts the runtime into temporary storage and installs the pack
into a disposable package database. Python 3's `ctypes` calls the shared
library directly. No controller checkout or compiler is needed. The test
checks payload, ownership, invalid and incomplete catalogs, the peer
argument in all three forms, and independent fallback for each form.
Three trial upgrades change one `no-links` form at a time. The test uses
`jq` to verify the exact new wording and the two unchanged forms. Each
downgrade must restore all three original values. The test also purges
and reinstalls the pack, keeping both old host paths and both administrator
paths intact. The package build itself requires only Bash, GNU core
utilities and Debian packaging tools.

## Release

After the native gate passes and the exact tested tree merges to main, tag
the first release `v1.0.0`. The release job uses the same package command
as a local build.

```sh
bash build-package.sh 1.0.0-1 release
```

The job publishes one `Architecture: all`, `Multi-Arch: foreign` package,
a corresponding source archive, `release-manifest.json` and `SHA256SUMS`.
Scheduled signed APT intake discovers the manifest. Verify the same package
digest in both Debian 13 indexes before switching a consumer. An incompatible
catalog contract requires a new versioned directory and coordinated consumer
release. Future locales use their own repositories and lowercase package
names, with canonical locale filenames and the same validation workflow.
