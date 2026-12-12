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

mkdir -p "$work/T.app/Contents/MacOS" "$work/T.app/Contents/Helpers/H.app/Contents/MacOS"
cp "$work/adhoc" "$work/T.app/Contents/MacOS/T"
cp "$work/adhoc" "$work/T.app/Contents/Helpers/H.app/Contents/MacOS/H"
printf '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict><key>com.apple.security.custom-x18-abi-toggle</key><true/></dict></plist>\n' > "$work/helper.plist"
codesign --force --sign - --entitlements "$work/helper.plist" "$work/T.app/Contents/Helpers/H.app" 2> /dev/null
SIGN_PATHS="$work/T.app" "$here/../scripts/sign.sh" > /dev/null
check "a nested helper keeps its entitlements" 'codesign -d --entitlements - "$work/T.app/Contents/Helpers/H.app" 2>&1 | grep -q custom-x18-abi-toggle'

mkdir -p "$work/tree/lib/wine" "$work/tree/lib/wine/aarch64-unix/wine.app/Contents/MacOS"
cp "$work/adhoc" "$work/tree/lib/wine/ntdll.so"
printf 'text\n' > "$work/tree/lib/wine/notes.txt"
cp "$work/adhoc" "$work/tree/lib/wine/aarch64-unix/wine.app/Contents/MacOS/wine"
codesign --force --sign - --entitlements "$work/helper.plist" "$work/tree/lib/wine/aarch64-unix/wine.app" 2> /dev/null
codesign --remove-signature "$work/tree/lib/wine/ntdll.so"
SIGN_PATHS="$work/tree" "$here/../scripts/sign.sh" > /dev/null
check "a plain folder has each of its Mach-O files signed" 'codesign --verify --strict "$work/tree/lib/wine/ntdll.so"'
check "a bundle inside a plain folder keeps its entitlements" 'codesign -d --entitlements - "$work/tree/lib/wine/aarch64-unix/wine.app" 2>&1 | grep -q custom-x18-abi-toggle'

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
