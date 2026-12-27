"""Export only the pinned, upstream AASIST-L checkpoint. Run from the project root."""
import hashlib
import json
from pathlib import Path
import sys
import numpy as np
import onnx
import torch

root = Path(sys.argv[1]).resolve()
out = Path(sys.argv[2]).resolve()
out.mkdir(parents=True, exist_ok=True)
files = {
    "models/weights/AASIST-L.pth": "814331d088032bb4c3fa61cc014789eadeed464209dd094ab3a2dd6ffbdce27a",
    "models/AASIST.py": "9e0d3e80937dd0577beea7883098465a479da23a198ebc0d712abcc59b0bec50",
    "config/AASIST-L.conf": "9e2e2610b2260b421bf2083646dde4747a6a5cdd138015066d83bc61b6b214cf",
}
for name, expected in files.items():
    if hashlib.sha256((root/name).read_bytes()).hexdigest() != expected:
        raise ValueError("Unexpected upstream file: " + name)
sys.path.insert(0, str(root/'models'))
from AASIST import Model

class Detector(torch.nn.Module):
    def __init__(self):
        super().__init__()
        config = json.loads((root/'config/AASIST-L.conf').read_text())
        self.net = Model(config['model_config'])
        self.net.load_state_dict(torch.load(root/config['model_path'], map_location='cpu', weights_only=True))

    def forward(self, waveform):
        return self.net(waveform)[1]

torch.set_num_threads(1)
torch.manual_seed(91)
model = Detector().eval()
if __name__ == '__main__':
    path = out/'aasist-l.onnx'
    with torch.no_grad():
        torch.onnx.export(model, torch.randn(1,64600), path, input_names=['waveform'],
                          output_names=['logits'], opset_version=17, dynamo=False)
    graph = onnx.load(path)
    onnx.checker.check_model(graph)
    assert all(t.data_type != onnx.TensorProto.FLOAT16 for t in graph.graph.initializer)
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    print(path.stat().st_size, digest)
    (out/'audio.json').write_text(json.dumps(dict(version='AASIST-L · '+digest[:8], sha256=digest,
        bytes=path.stat().st_size, sampleRate=16000, samples=64600), indent=2)+'\n')
