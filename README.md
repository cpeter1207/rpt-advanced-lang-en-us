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
and [consumer validation](https://github.com/cpeter1207/rpt_advanced/blob/5751f384/rust/core/src/messages.rs#L1477).
The validator reads the candidate as the English baseline so embedded
English cannot fill in a missing form.

On Debian 13 with an already built v1 validator, run

```sh
bash tests/package-smoke.sh /path/to/validator
```

The test installs into a disposable package database. It checks the
payload, ownership, malformed and missing catalogs, independent fallback,
a changed speech form, downgrade, purge and reinstall. It keeps both old
host paths and both administrator paths intact.

For the initial package only, no released validator exists. The pull request
builds a test executable from the pinned Core checkout and runs the original
message tests on native amd64 and arm64. To reproduce it, use controller
commit `5751f384244e64f838729e7de3315a32d9042ef8` with its locked Rust
toolchain and released provider development packages.

```sh
bash tests/build-validator.sh /path/to/rpt_advanced .work/validator
bash tests/package-smoke.sh .work/validator
```

Before subsequent wording-only releases, replace the bootstrap build step
with the released prebuilt validators for supported consumers. Run the same
installed-pack test against each. The validator accepts one file path,
fails on an invalid baseline and emits the rendered `no-links` forms so
the test can compare installed versions. The package build itself requires
only Bash, GNU core utilities and Debian packaging tools.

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
