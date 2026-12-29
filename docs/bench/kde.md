Machine: Intel(R) Xeon(R) Processor @ 2.10GHz, 4 threads, 16 GB RAM
Drawing: llvmpipe (LLVM 23.1.7, 256 bits) (software)
KDE: KWin 6.8.4, Qt 6.12.1
Setup: 2560x1440, 10 windows, 30 runs each, default settings, Meta held for 80 ms and timed from its release. Each cell is median / 95th percentile / worst.

| | KDE Overview |
| --- | --- |
| 1. Meta released to first frame drawn (ms) | 38 / 45 / 48 |
| 1. Meta released to first frame on screen (ms) | 38 / 45 / 48 |
| 1. Meta released to dock visible in a screenshot (ms) | 3 / 38 / 42 |
| 1. Meta released to workspace moving in a screenshot (ms) | 3 / 10 / 13 |
| 2. Meta released to the finished picture on screen (ms) | 113 / 134 / 152 |
| 2. Meta released to the last frame drawn (ms) | 119 / 165 / 178 |
| 3. Time between frames while opening (ms) | 76.1 / 109.6 / 111.3 |
| 3. Time KWin spends drawing one frame (ms) | 45.7 / 88.5 / 110.9 |
| 3. Dropped frames per opening (60 Hz) | 4 / 6 / 6 of 2.1 drawn |
| 4. Letter pressed to the next frame on screen (ms) | 38 / 72 / 106 |
| 4. Results complete in one screenshot right after the letter | 10 of 10 |
| 5. Idle CPU added (% of one core) | +0.17 (0.17 with, 0.00 without) |
| 5. Memory added (MB) | +365 (565 with, 199 without) |
| Runs that did not work | 0 |
