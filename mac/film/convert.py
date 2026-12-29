"""Rebuild the optional, offline 320x192 movie filter with torch 2.7 and coremltools 9.
Run in a directory containing both .pth files from the Real-ESRGAN v0.2.5.0 release
https://github.com/xinntao/Real-ESRGAN/releases/tag/v0.2.5.0
"""
import coremltools as ct
import torch
from torch import nn


class Vision(nn.Module):
    """SRVGGNetCompact for the two general-x4v3 checkpoints."""

    def __init__(self, params):
        super().__init__()
        layers = []
        for index in range(67):
            weight = params[f"body.{index}.weight"]
            if weight.ndim == 4:
                layers.append(nn.Conv2d(weight.shape[1], weight.shape[0], 3, padding=1))
            else:
                layers.append(nn.PReLU(weight.shape[0]))
        self.body = nn.Sequential(*layers)
        self.tile = nn.PixelShuffle(4)
        self.load_state_dict(params)

    def forward(self, x):
        base = nn.functional.interpolate(x, scale_factor=4, mode="nearest")
        return (base + self.tile(self.body(x))) * 255.


def checkpoint(name):
    return torch.load(f"realesr-general-{name}.pth", map_location="cpu", weights_only=True)["params"]


if __name__ == "__main__":
    torch.set_num_threads(3)
    sharp, soft = checkpoint("x4v3"), checkpoint("wdn-x4v3")
    net = Vision({k: .87 * v + .13 * soft[k] for k, v in sharp.items()}).eval()
    with torch.inference_mode():
        source = torch.rand(1, 3, 192, 320)
        traced = torch.jit.trace(net, source, check_trace=False)
        model = ct.convert(
            traced,
            inputs=[ct.ImageType(name="source", shape=source.shape, scale=1/255.,
                                 color_layout=ct.colorlayout.RGB)],
            outputs=[ct.ImageType(name="output", color_layout=ct.colorlayout.RGB)],
            minimum_deployment_target=ct.target.macOS13,
            compute_precision=ct.precision.FLOAT16,
            skip_model_load=True,
        )
        model.author = "Xintao Wang et al."
        model.short_description = "Real-ESRGAN general-x4v3, 320x192 RGB. Original footage is processed locally."
        model.save("RideFilm.mlpackage")
