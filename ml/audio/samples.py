"""Prepare a local-only evaluation directory. No recordings go into either mobile bundle."""
import json
from pathlib import Path
import subprocess as sp
import sys
import tarfile

out = Path(sys.argv[1])
out.mkdir(exist_ok=True, parents=True)
revision = '70bb2e84b976b7e960aa89f1c648e09c59f894dd'
speakers = {
    'en_us': ('Samantha', ['Today the library opens in the morning. We will meet at the door and walk to the park together.',
        'On Saturday we visited the new museum by the station and later had lunch in the square.',
        'Please bring the blue umbrella, a warm jacket and a pair of shoes for the long walk home.',
        'There are three letters for you on the kitchen table and I left a small package on the chair near the front door.']),
    'es_419': ('Paulina', ['Hoy la biblioteca abre por la mañana. Nos vamos a encontrar en la puerta para caminar juntos al parque.',
        'El sábado visitamos el nuevo museo junto a la estación y después almorzamos en la plaza.',
        'Trae el paraguas azul, una chaqueta abrigada y un par de zapatos para la caminata de regreso.',
        'Hay tres cartas para ti en la mesa de la cocina y dejé un paquete en la silla junto a la puerta de entrada.']),
}
def convert(source, target, rate):
    sp.run(['ffmpeg','-v','error','-y','-i',str(source),'-ac','1','-ar',str(rate),str(target)], check=True)

for language, (name, sentences) in speakers.items():
    for i, speed in enumerate([125, 150, 180, 215]):
        wav = out / f'{language}-tts-{i}.wav'
        temp = out / 'voice.aiff'
        sp.run(['say','-v',name,'-r',str(speed),'-o',str(temp), sentences[i]],check=True)
        convert(temp,wav,16000)
        temp.unlink()
    print('Synthetic', language, flush=True)
    if '--reuse-human' in sys.argv:
        assert len(list(out.glob(language+'-human-*.wav'))) == 10
        continue
    url = f'https://huggingface.co/datasets/google/fleurs/resolve/{revision}/data/{language}/audio/dev.tar.gz'
    files = []
    with sp.Popen(['curl','--retry','2','-fsSL','--range','0-15000000',url],stdout=sp.PIPE) as fetch:
        try:
            with tarfile.open(fileobj=fetch.stdout,mode='r|gz') as archive:
                for part in archive:
                    if part.isfile() and part.name.endswith('.wav') and 150000 <= part.size <= 2000000:
                        path = out / f'{language}-human-{len(files)}.wav'
                        path.write_bytes(archive.extractfile(part).read())
                        files.append(part.name)
                    if len(files)==10: break
        finally:
            fetch.terminate()
    assert len(files)==10
    (out/f'{language}-files.json').write_text(json.dumps(files))
    print('Human',language,len(files),flush=True)
for file in out.glob('*.wav'):
    sp.run(['ffmpeg','-v','error','-y','-i',str(file),'-c:a','libopus','-b:a','24k','-ar','48000','-ac','1',str(file.with_suffix('.opus'))],check=True)
