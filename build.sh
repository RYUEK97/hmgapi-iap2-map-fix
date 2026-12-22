#!/bin/sh
# out/HMG-API-iAP2-Map-Fix-<버전>-USB.zip을 만든다 (python3 필요)
cd "$(dirname "$0")" && exec python3 - <<'P'
import os, re, zipfile
v = re.search(r'^package-version=(.+)$', open('package/NEMESIS.data', encoding='utf-8').read(), re.M).group(1)
for k, n in (('short-desc', 64), ('detailed-desc', 256)):   # NEMESIS가 더 긴 것을 거부한다
    s = re.search(k + r'="([^"]*)"', open('package/NEMESIS.data', encoding='utf-8').read()).group(1)
    assert len(s) <= n, '%s: %d자 (최대 %d)' % (k, len(s), n)
os.makedirs('out', exist_ok=True)
def add(z, path, name):
    i = zipfile.ZipInfo(name, (2026, 1, 1, 0, 0, 0)); i.compress_type = zipfile.ZIP_DEFLATED
    i.external_attr = (0o100755 if name.endswith('.sh') else 0o100644) << 16
    z.writestr(i, open(path, 'rb').read())
inner = 'out/local.hmgapi.iap2.v040.zip'
with zipfile.ZipFile(inner, 'w') as z:
    for d, ds, fs in os.walk('package'):
        ds.sort()
        for f in sorted(fs): add(z, os.path.join(d, f), os.path.relpath(os.path.join(d, f), 'package'))
out = 'out/HMG-API-iAP2-Map-Fix-%s-USB.zip' % v
with zipfile.ZipFile(out, 'w') as z:
    add(z, 'usb/NEMESIS.data', 'NEMESIS.data'); add(z, 'usb/README-KO.txt', 'README-KO.txt'); add(z, inner, 'packages/local.hmgapi.iap2.v040.zip')
print(out)
P
