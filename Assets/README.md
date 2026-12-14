# Assets

The images and sounds that the build copies into the app, and the README's images.

| File | What it is | Used for |
|---|---|---|
| `CaseLid/lid.json` | The source hash, the camera, and the data for each frame | A record of how the frames were made |
| `CaseFront.png` | The closed case, upright, with the light facing you | How the case looks when you point |
| `CaseLid/lid-00.png` to `lid-11.png` | The lid going from open to closed | The connection steps |
| `TapClick/click.wav` | A mouse button going down and up (96 ms) | The sound of a tap that clicks |
| `NotchShimmer.wav` | Air and two glass bells (652 ms) | The sound of the notch opening |
| `AppIcon.icns` | Sýna's mark: the case in ink outline with a yellow dot, on a cream tile | The app icon |
| `Readme/` | The icon, the connect animation, and the app's screens | The project README |

## Sources and licenses

The MIT License at the top of this project does not cover this folder.

- The case images are Heyra's own art. `Scripts/render-case-art.py` builds the
  case, lid and earbuds from simple shapes in Blender and renders them; it reads
  no outside model.
- The two sounds use parts from cuelume, MIT license, (c) 2026 Daniel Belyi. See
  `TapClick/LICENSE-cuelume.txt`.

## Make the case images again

You need Blender. Run this command from the project folder. It writes to
`work/case-art`, with review sheets over a light and a dark stage in
`work/case-art/review`. Add `--preview` after the `--` for quick small renders.

```sh
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup --python Scripts/render-case-art.py
```

Then copy `work/case-art/case-pointer.png` to `Assets/CaseFront.png`, and copy
`work/case-art/lid/*` to `Assets/CaseLid/`.

All the images use one camera, 12° above the front of the case, so the frames line
up. The script checks that the earbuds never touch the lid or the body at any lid
angle, and records the result in `lid.json`. Blender's colour pipeline cannot show
Heyra yellow, so the status light is painted onto each finished image in exact
#FFBC00.

## Make the app icon again

`swift Scripts/draw-art.swift <folder>` writes `AppIcon.iconset/` there. Turn it
into the icon with `iconutil -c icns`.

## Make the README images again

You need Pillow and ffmpeg. Run this from the project folder after a build:

```sh
"Sýna.app/Contents/MacOS/Syna" --check-home --preview-directory /tmp/previews
python3 Scripts/make-readme-images.py /tmp/previews
```
