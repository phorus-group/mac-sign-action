#!/bin/bash
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d "$here/work.XXXXXX")"
trap 'rm -rf "$work"' EXIT
fail=0
search_list_before="$(security list-keychains -d user)"

check() {
  if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi
}

printf 'int main(void) { return 0; }\n' > "$work/main.c"
clang -o "$work/adhoc" "$work/main.c"
cp "$work/adhoc" "$work/certified"

SIGN_PATHS="$work/adhoc" GITHUB_OUTPUT="$work/adhoc.out" "$here/../scripts/sign.sh" > /dev/null
details="$(codesign -dv "$work/adhoc" 2>&1)"
check "no certificate signs ad hoc" 'printf "%s" "$details" | grep -q "Signature=adhoc"'
check "ad hoc reports ad-hoc" 'grep -q "certificate-sha1=ad-hoc" "$work/adhoc.out"'

password="$(openssl rand -hex 12)"
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj "/CN=testname" \
  -addext "extendedKeyUsage=codeSigning" -addext "keyUsage=digitalSignature" \
  -keyout "$work/key.pem" -out "$work/cert.pem" 2> /dev/null
legacy=""
if openssl pkcs12 -help 2>&1 | grep -q -- "-legacy"; then legacy="-legacy"; fi
openssl pkcs12 -export $legacy -inkey "$work/key.pem" -in "$work/cert.pem" -passout "pass:$password" -out "$work/cert.p12"
expected="$(openssl x509 -in "$work/cert.pem" -noout -fingerprint -sha1 | sed 's/.*=//' | tr -d ':')"

SIGN_PATHS="$work/certified" CERTIFICATE_BASE64="$(base64 < "$work/cert.p12")" CERTIFICATE_PASSWORD="$password" \
  GITHUB_OUTPUT="$work/certified.out" "$here/../scripts/sign.sh" > /dev/null
details="$(codesign -dvv "$work/certified" 2>&1)"
check "the certificate signs" 'printf "%s" "$details" | grep -q "Authority=testname"'
check "the reported SHA-1 is the certificate's" 'grep -q "certificate-sha1=$expected" "$work/certified.out"'
check "hardened runtime is off" '! printf "%s" "$details" | grep -q "(runtime)"'
check "the temporary keychain is removed" '! security list-keychains | grep -q "$work"'
check "the keychain search list is restored" '[ "$(security list-keychains -d user)" = "$search_list_before" ]'

exit "$fail"
