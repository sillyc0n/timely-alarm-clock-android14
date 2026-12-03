#!/usr/bin/env bash
set -euo pipefail
project_dir=$(cd -- "$(dirname -- "$0")" && pwd)
default_source='Timely Alarm Clock_1.3.2_APKPure.apk'
default_output=dist/timely-1.3.2-android14.apk
source_hash=40def80f41cf471d7e37242eeda97444285c0d2a76f57543ccb7eb044af91669

usage() {
    cat <<'HELP'
Usage: build.sh [SOURCE.apk [OUTPUT.apk]]

Apply the Timely 1.3.2 interoperability patches and sign the result.
Without arguments, use the original APK and dist/ in the patch project.
Paths supplied as arguments are relative to the current directory.
Set ANDROID_BUILD_TOOLS to override Android SDK Build Tools discovery.
HELP
}

case "${1:-}" in
    -h|--help) usage; exit 0 ;;
esac
if (( $# > 2 )); then
    usage >&2
    exit 2
fi

source_apk=${1:-"$project_dir/$default_source"}
output=${2:-"$project_dir/$default_output"}
[[ "$source_apk" = /* ]] || source_apk="$PWD/$source_apk"
[[ "$output" = /* ]] || output="$PWD/$output"

for tool in apktool python3 keytool; do
    command -v "$tool" >/dev/null || { echo "Missing tool $tool" >&2; exit 1; }
done
if [[ ! -f "$source_apk" ]]; then
    echo "Source APK not found at $source_apk" >&2
    exit 1
fi
if [[ -d "$output" || "$source_apk" -ef "$output" ]]; then
    echo "Choose an output file distinct from the source APK." >&2
    exit 1
fi
python3 - "$source_apk" "$source_hash" <<'PYTHON'
import hashlib
import sys
from pathlib import Path

source = Path(sys.argv[1])
if hashlib.sha256(source.read_bytes()).hexdigest() != sys.argv[2]:
    raise SystemExit(
        f"Unsupported source APK: {source}\n"
        f"Use the original Timely 1.3.2 APK with SHA-256 {sys.argv[2]}"
    )
PYTHON

if [[ -n "${ANDROID_BUILD_TOOLS:-}" ]]; then
    build_tools=$ANDROID_BUILD_TOOLS
    for tool in apksigner zipalign aapt; do
        [[ -x "$build_tools/$tool" ]] || { echo "Missing $build_tools/$tool" >&2; exit 1; }
    done
    apksigner="$build_tools/apksigner"
    zipalign="$build_tools/zipalign"
    aapt="$build_tools/aapt"
elif command -v apksigner >/dev/null && command -v zipalign >/dev/null && command -v aapt >/dev/null; then
    apksigner=$(command -v apksigner)
    zipalign=$(command -v zipalign)
    aapt=$(command -v aapt)
else
    build_tools=$(python3 - <<'PYTHON'
import os
import re
from pathlib import Path

roots = [
    os.environ.get("ANDROID_SDK_ROOT"),
    os.environ.get("ANDROID_HOME"),
    Path.home() / "Library/Android/sdk",
    Path.home() / "Android/Sdk",
]
tools = ("apksigner", "zipalign", "aapt")
for root in filter(None, roots):
    candidates = [
        directory for directory in (Path(root) / "build-tools").glob("*")
        if re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", directory.name)
        and all((directory / tool).is_file() and os.access(directory / tool, os.X_OK)
                for tool in tools)
    ]
    if candidates:
        print(max(candidates, key=lambda path: tuple(map(int, path.name.split(".")))))
        break
else:
    raise SystemExit("Install Android SDK Build Tools or set ANDROID_BUILD_TOOLS.")
PYTHON
    )
    apksigner="$build_tools/apksigner"
    zipalign="$build_tools/zipalign"
    aapt="$build_tools/aapt"
fi

output_dir=$(dirname -- "$output")
mkdir -p -- "$output_dir"
work_dir=$(mktemp -d "$output_dir/.build.XXXXXXXX")
key_work=
trap 'rm -rf -- "$work_dir"; if [[ -n "$key_work" ]]; then rm -rf -- "$key_work"; fi' EXIT
signing_dir="$project_dir/.signing"

apktool d -f "$source_apk" -o "$work_dir/decoded"
python3 "$project_dir"/patches/apply.py "$work_dir/decoded"
apktool b "$work_dir/decoded" -o "$work_dir/rebuilt.apk"
python3 "$project_dir"/patches/repack.py "$source_apk" "$work_dir/rebuilt.apk" "$work_dir/unsigned.apk"
"$zipalign" -f 4 "$work_dir/unsigned.apk" "$work_dir/aligned.apk"

if [[ ! -d "$signing_dir" ]]; then
    key_work=$(mktemp -d "$project_dir/.signing-build.XXXXXXXX")
    (
        umask 077
        mkdir "$key_work/signing"
        python3 -c 'import secrets; print(secrets.token_hex(24))' > "$key_work/signing/password"
        keytool -genkeypair -storetype PKCS12 -keystore "$key_work/signing/timely.p12" \
            -storepass:file "$key_work/signing/password" -alias timely \
            -dname 'CN=Timely Local Sideload' -keyalg RSA -keysize 3072 -validity 10000
        python3 - "$key_work/signing" "$signing_dir" <<'PYTHON'
import os
import sys

try:
    os.rename(sys.argv[1], sys.argv[2])
except OSError:
    # Another build can publish its complete key directory first.
    if not os.path.isdir(sys.argv[2]):
        raise
PYTHON
    )
fi
if [[ ! -f "$signing_dir/timely.p12" || ! -f "$signing_dir/password" ]]; then
    echo "Restore the local keystore and password in $signing_dir" >&2
    exit 1
fi

"$apksigner" sign --ks "$signing_dir/timely.p12" --ks-key-alias timely \
    --ks-pass "file:$signing_dir/password" --v1-signing-enabled true --v2-signing-enabled true \
    --v3-signing-enabled true --v4-signing-enabled false \
    --out "$work_dir/signed.apk" "$work_dir/aligned.apk"
"$apksigner" verify --verbose --print-certs "$work_dir/signed.apk"
"$zipalign" -c 4 "$work_dir/signed.apk"
"$aapt" dump badging "$work_dir/signed.apk" > "$work_dir/badging"
grep -Fx "targetSdkVersion:'24'" "$work_dir/badging"
grep -Fx "sdkVersion:'15'" "$work_dir/badging"
grep -F "package: name='ch.bitspin.timely' versionCode='34' versionName='1.3.2'" "$work_dir/badging"
mv -f "$work_dir/signed.apk" "$output"
python3 - "$output" <<'PYTHON'
import hashlib
import sys
from pathlib import Path

output = Path(sys.argv[1])
print(f"{hashlib.sha256(output.read_bytes()).hexdigest()}  {output}")
PYTHON
