"""Stage pinned native build dependencies. Run once on the build host, never on device."""
import hashlib
import io
from pathlib import Path
import subprocess
import sys
import tarfile
import zipfile

cache = Path(sys.argv[1] if len(sys.argv)>1 else '~/.cache/antinex/audio').expanduser().resolve()
cache.mkdir(exist_ok=True, parents=True)
base = Path(__file__).resolve().parents[2]
out = base/'third_party/audio'
out.mkdir(exist_ok=True,parents=True)
def get(name, url, sha):
    path = cache/name
    if not path.exists():
        subprocess.run(['curl','-fsSL','--retry','3',url,'-o',str(path)],check=True)
    with path.open('rb') as f:
        if hashlib.file_digest(f,'sha256').hexdigest()!=sha:
            raise ValueError('Unexpected archive: '+name)
    return path

xiph='https://downloads.xiph.org/releases/'
notices=[]
for name, url, sha in [
    ('opus',xiph+'opus/opus-1.5.2.tar.gz','65c1d2f78b9f2fb20082c38cbe47c951ad5839345876e46941612ee87f9a7ce1'),
    ('libogg',xiph+'ogg/libogg-1.3.5.tar.gz','0eb4b4b9420a0f51db142ba3f9c64b333f826532dc0f48c6410ae51f4799b664'),
    ('opusfile',xiph+'opus/opusfile-0.12.tar.gz','118d8601c12dd6a44f52423e68ca9083cc9f2bfe72da7a8c1acb22a80ae3550b'),
    ('vad','https://codeload.github.com/wiseman/py-webrtcvad/tar.gz/refs/tags/2.0.10','003c7681f7616221f6c4cfb748c9bd2b95a8f5367f16d276c7e984786e510c62')]:
    with tarfile.open(get(name+'.tar.gz',url,sha)) as archive:
        archive.extractall(out,filter='data')
        root=out/archive.getnames()[0].split('/')[0]
        notices.append(url+'\n'+(root/('LICENSE' if name=='vad' else 'COPYING')).read_text())
with zipfile.ZipFile(get('ort.zip','https://api.nuget.org/v3-flatcontainer/microsoft.ml.onnxruntime/1.23.2/microsoft.ml.onnxruntime.1.23.2.nupkg',
                         '25fe172f7fcdf34f2b5b02c8b997f6b88abc282956849d4af4335af23d0c4e4a')) as ort:
    for name in ort.namelist():
        if name.startswith('build/native/include/') or name.endswith('osx-arm64/native/libonnxruntime.dylib'):
            ort.extract(name,out)
    with zipfile.ZipFile(io.BytesIO(ort.read('runtimes/android/native/onnxruntime.aar'))) as aar:
        for name in aar.namelist():
            if name.endswith('/libonnxruntime.so'):
                aar.extract(name,out)
    if sys.platform=='darwin':
        with zipfile.ZipFile(io.BytesIO(ort.read('runtimes/ios/native/onnxruntime.xcframework.zip'))) as ios:
            ios.extractall(out)
    notices.extend(['ONNX Runtime 1.23.2',ort.read('LICENSE').decode(),ort.read('ThirdPartyNotices.txt').decode()])
(base/'shared/models/AudioDependencies.txt').write_text('\n\n'.join(notices))
