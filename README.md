# Region-Adaptive Thresholding for Microbubble Detection

Developers: Mik Driver (40244456) and Samuel Menna

This project extends [IMPACT-L/ULMThresholdAnalysis](https://github.com/IMPACT-L/ULMThresholdAnalysis) with a frame-based microbubble detector for Ultrasound Localization Microscopy (ULM). We compare two thresholds on **real in vivo mouse data**:

- **Global threshold:** one cutoff applied everywhere in the image.
- **Region-adaptive threshold:** a two-pass method. A loose first pass is used to estimate local bubble density with Kernel Density Estimation (KDE). Dense regions then get a lenient cutoff and sparse regions a strict one.

Both detectors are scored with the original repository's evaluation code (SSIM, Dice, PSNR in dense and sparse regions).

## What we added

| File | Purpose |
|---|---|
| `preview_mouse_data.py` | Extracts a short preview of frames from the raw dataset. |
| `mouse_9/filter.m` | Beamforms the raw data with the MUST toolbox and removes tissue signal with an SVD clutter filter. |
| `bubble_detection.m` | Finds local intensity peaks in each filtered frame and saves them as bubble candidates (no threshold yet). |
| `compare_thresholds.m` | Applies the global and adaptive thresholds, renders ULM images, and computes SSIM, Dice and PSNR against a strict-threshold reference. |

## Data

In vivo mouse ultrasound data from FRDR: [dataset link](https://www.frdr-dfdr.ca/repo/dataset/b41b7b0d-885f-4293-8b7a-ea606a328c46). We used acquisition `mouse_9`. Download it and place its files (including `sequence.json`) in the `mouse_9` folder.

## Dependencies

- MATLAB with the Image Processing Toolbox (we used Concordia University's MATLAB license).
- [MUST toolbox](https://www.biomecardio.com/MUST/) for beamforming, placed in `mouse_9/MUST`.
- Python 3 for `preview_mouse_data.py`.

## Reproducing the experiments

1. Run `preview_mouse_data.py` to extract the preview frames into `mouse_9`.
2. In MATLAB, set `mouse_9` as the current folder and run `filter.m`.
3. In the same MATLAB session, run `bubble_detection.m`. It saves `bubble_candidates_preview.mat`.
4. Run `compare_thresholds.m`. It prints the detection counts and the metrics table and shows the ULM comparison figure.

Threshold multipliers and the KDE smoothing width are set at the top of each detector function in `compare_thresholds.m`.

## Results

On 100 frames, the adaptive detector kept 4,802 of 379,091 candidates versus 18,424 for the global detector. It produced a cleaner ULM image and agreed better with the reference in dense regions (Dice 0.61 vs 0.26). Because the injection site was unknown and no ground truth exists, we could not confirm that the detections are microbubbles. Full results and discussion are in the Colab notebook: *[link]*.

## References

- Original repository: [IMPACT-L/ULMThresholdAnalysis](https://github.com/IMPACT-L/ULMThresholdAnalysis)
- Original paper: [arXiv:2411.07426](https://arxiv.org/abs/2411.07426) (SPIE Medical Imaging 2026)
- See the original repository and the FRDR record for code and data licensing.
