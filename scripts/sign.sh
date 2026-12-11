#!/bin/bash
set -euo pipefail

read -r -a targets <<< "${SIGN_PATHS:?SIGN_PATHS is empty}"
identity="-"
keychain=""
search_list=()

cleanup() {
  if [ -n "$keychain" ]; then
    if [ "${#search_list[@]}" -gt 0 ]; then
      security list-keychains -d user -s "${search_list[@]}" 2>/dev/null || true
    fi
    security delete-keychain "$keychain" 2>/dev/null || true
  fi
}
trap cleanup EXIT

if [ -n "${CERTIFICATE_BASE64:-}" ]; then
  work="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-.}}/sign.XXXXXX")"
  keychain="$work/signing.keychain-db"
  keychain_password="$(openssl rand -hex 24)"
  printf '%s' "$CERTIFICATE_BASE64" | base64 --decode > "$work/certificate.p12"
  security create-keychain -p "$keychain_password" "$keychain"
  security set-keychain-settings -lut 3600 "$keychain"
  security unlock-keychain -p "$keychain_password" "$keychain"
  security import "$work/certificate.p12" -k "$keychain" -P "${CERTIFICATE_PASSWORD:-}" -T /usr/bin/codesign
  security set-key-partition-list -S apple-tool:,apple: -s -k "$keychain_password" "$keychain" > /dev/null
  while IFS= read -r line; do
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line#\"}"
    search_list+=("${line%\"}")
  done < <(security list-keychains -d user)
  security list-keychains -d user -s "$keychain" "${search_list[@]}"
  identity="$(security find-identity -p codesigning "$keychain" | awk '$1 == "1)" && $2 ~ /^[0-9A-F]+$/ && length($2) == 40 {print $2; exit}')"
  if [ -z "$identity" ]; then
    security find-identity -p codesigning "$keychain"
    echo "No code signing identity in the certificate" >&2
    exit 1
  fi
  rm -f "$work/certificate.p12"
fi

entitlements=(--preserve-metadata=entitlements)
if [ -n "${ENTITLEMENTS:-}" ]; then
  entitlements=(--entitlements "$ENTITLEMENTS")
fi
keychain_option=()
if [ -n "$keychain" ]; then
  keychain_option=(--keychain "$keychain")
fi

for target in "${targets[@]}"; do
  codesign --force --deep --timestamp=none --sign "$identity" \
    ${keychain_option[@]+"${keychain_option[@]}"} ${entitlements[@]+"${entitlements[@]}"} "$target"
  codesign --verify --deep --strict "$target"
done

if [ "$identity" = "-" ]; then
  echo "Signed ad hoc"
  sha1="ad-hoc"
else
  echo "Signed with the certificate with SHA-1 $identity"
  sha1="$identity"
fi
if [ -n "${GITHUB_OUTPUT:-}" ]; then
  echo "certificate-sha1=$sha1" >> "$GITHUB_OUTPUT"
fi
