Machine: Intel(R) Xeon(R) Processor @ 2.10GHz, 4 threads, 16 GB RAM
Drawing: llvmpipe (LLVM 23.1.7, 256 bits) (software)
KDE: KWin 6.8.4, Qt 6.12.1
Setup: 2560x1440, 10 windows, 30 runs each, default settings, Meta held for 80 ms and timed from its release. Each cell is median / 95th percentile / worst.

| | KDE Overview |
| --- | --- |
| 1. Meta released to first frame drawn (ms) | 59 / 84 / 100 |
| 1. Meta released to first frame on screen (ms) | 59 / 84 / 100 |
| 1. Meta released to dock visible in a screenshot (ms) | 46 / 89 / 93 |
| 1. Meta released to workspace moving in a screenshot (ms) | 47 / 102 / 122 |
| 2. Meta released to the finished picture on screen (ms) | 77 / 97 / 116 |
| 2. Meta released to the last frame drawn (ms) | 59 / 99 / 100 |
| 3. Time between frames while opening (ms) | 36.3 / 50.3 / 50.3 |
| 3. Time KWin spends drawing one frame (ms) | 51.5 / 79.5 / 94.7 |
| 3. Dropped frames per opening (60 Hz) | 0 / 2 / 2 of 1.2 drawn |
| 4. Letter pressed to the next frame on screen (ms) | 36 / 61 / 64 |
| 4. Results complete in one screenshot right after the letter | 10 of 10 |
| 5. Idle CPU added (% of one core) | -0.03 (0.00 with, 0.03 without) |
| 5. Memory added (MB) | +267 (468 with, 202 without) |
| Runs that did not work | 0 |
