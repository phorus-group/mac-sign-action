# mac-sign-action

[![GitHub license](https://img.shields.io/badge/license-Apache%20License%202.0-blue.svg?style=flat)](https://www.apache.org/licenses/LICENSE-2.0)

GitHub Action that signs Mac code ad hoc or with one self-signed certificate, without an Apple
Developer ID.

---

## Table of contents

- [Usage](#usage)
- [Inputs and outputs](#inputs-and-outputs)
- [Building and contributing](#building-and-contributing)

---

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

Run the tests with `tests/run.sh`.

## Authors and acknowledgment

Developed and maintained by the [Phorus Group](https://phorus.group) team.
