import sys
from zipfile import ZipFile

source, rebuilt, output = sys.argv[1:]
replacements = {"AndroidManifest.xml", "classes.dex"}
old_signatures = {"META-INF/CERT.RSA", "META-INF/CERT.SF", "META-INF/MANIFEST.MF"}

with ZipFile(source) as original, ZipFile(rebuilt) as patched, ZipFile(output, "w") as merged:
    for info in original.infolist():
        if info.filename in old_signatures:
            continue
        archive = patched if info.filename in replacements else original
        merged.writestr(info, archive.read(info.filename))
