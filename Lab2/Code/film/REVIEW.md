# Surface Laptop Ultra video review — 2026-12-08

## Deliverable

`output/surface-ultra-2026-12-08.mp4` is an H.264/AAC MP4, 1080×1920, 30/1 fps, 3,600 frames, and exactly 120 seconds. The MP4 is 29,206,109 bytes. The source Xiaoxiao Mandarin narration is 113.184 seconds; the muxed audio stream is 120 seconds.

## Verification

- `python Lab2\Code\video.py probe` passed its format, duration, frame-rate, frame-count, codec, and audio checks; metadata is saved in `output/ffprobe-2026-12-08.json`.
- `ffmpeg -v error -i output\surface-ultra-2026-12-08.mp4 -f null -` decoded the full file without errors.
- HyperFrames check passed with `browserSkipped: false`, zero lint/runtime/layout/contrast errors or warnings, and 19/19 contrast samples passing. The motion audit was disabled.
- `output/contact-sheet-2026-12-08.jpg` contains decoded MP4 frames at 10, 30, 50, 70, 90, and 110 seconds. Visual review confirmed six distinct scenes, product imagery, readable Chinese text, and the touch-only/no-Surface-Pen caveat.

## Sources and scope

The claims and official product images are recorded in `../data/source.json`, `../data/facts.json`, and `assets/source-2026-12-08.json`. Sources: [Microsoft Surface Laptop Ultra](https://www.microsoft.com/en-us/surface/devices/surface-laptop-ultra) and [Microsoft Learn specifications](https://learn.microsoft.com/en-us/surface/tech-specs/surface-laptop-ultra-1stedition). Price, battery-life, and performance figures are excluded.

The soundtrack contains the requested `zh-CN-XiaoxiaoNeural` narration only; no background music or sound effects were added. No custom playback page or additional interface was created. The temporary local HyperFrames preview was verified and stopped.
