# mac-sign-action

[![GitHub license](https://img.shields.io/badge/license-Apache%20License%202.0-blue.svg?style=flat)](https://www.apache.org/licenses/LICENSE-2.0)

GitHub Action that signs Mac code ad hoc or with one self-signed certificate, without an Apple
Developer ID.

---

## Table of contents

- [What this action does](#what-this-action-does)
- [Usage](#usage)
- [Inputs and outputs](#inputs-and-outputs)
- [Building and contributing](#building-and-contributing)

---

## What this action does

- Without `certificate`, signs each path of `paths` ad hoc with `codesign --sign -`.
- With `certificate`, imports the `.p12` into a temporary keychain with a random password, signs
  each path with its identity, and deletes the keychain at the end, also after a failure.
- Signs with `--deep`, without the Hardened Runtime and without a timestamp, and with the
  entitlements of `entitlements` when it is set. Without it, each signed file and each nested
  bundle keeps the entitlements it was signed with.
- Signs a folder that is not a bundle file by file: each Mach-O file outside a bundle, then each
  bundle inside it.
- Runs `codesign --verify --deep --strict` on each file and bundle it signs.
- Returns the SHA-1 of the certificate, or `ad-hoc`, and writes it to the step summary.

The code is not notarised, so macOS asks the user to allow it under Privacy & Security on the first
start.

## Usage

```yaml
- uses: phorus-group/mac-sign-action@main
  id: sign
  with:
    paths: dist/MyApp.app
    certificate: ${{ secrets.MAC_SIGNING_CERTIFICATE }}
    certificate-password: ${{ secrets.MAC_SIGNING_PASSWORD }}

- run: echo "${{ steps.sign.outputs.certificate-sha1 }}"
```

## Inputs and outputs

| Name | Kind | Default | What it is |
|---|---|---|---|
| `paths` | Input | | Space-separated paths to sign |
| `certificate` | Input | | The certificate with its private key as a base64 `.p12`. Empty signs ad hoc. |
| `certificate-password` | Input | | Password of the `.p12` |
| `entitlements` | Input | | Path to an entitlements plist |
| `certificate-sha1` | Output | | SHA-1 of the certificate, or `ad-hoc` |

## Building and contributing

`tests/run.sh` signs a small program ad hoc and with a certificate made for the test, and checks
the signature with `codesign`.

## Authors and acknowledgment

Developed and maintained by the [Phorus Group](https://phorus.group) team.
