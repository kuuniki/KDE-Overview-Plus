Machine: Intel(R) Xeon(R) Processor @ 2.10GHz, 4 threads, 16 GB RAM
Drawing: llvmpipe (LLVM 23.1.7, 256 bits) (software)
KDE: KWin 6.8.4, Qt 6.12.1
Setup: 2560x1440, 10 windows, 30 runs each, default settings, Meta held for 80 ms and timed from its release. Each cell is median / 95th percentile / worst.

| | KDE Overview |
| --- | --- |
| 1. Meta released to first frame drawn (ms) | 38 / 45 / 46 |
| 1. Meta released to first frame on screen (ms) | 38 / 45 / 46 |
| 1. Meta released to dock visible in a screenshot (ms) | 3 / 33 / 70 |
| 1. Meta released to workspace moving in a screenshot (ms) | 3 / 31 / 108 |
| 2. Meta released to the finished picture on screen (ms) | 110 / 150 / 152 |
| 2. Meta released to the last frame drawn (ms) | 117 / 173 / 175 |
| 3. Time between frames while opening (ms) | 78.2 / 116.6 / 117.8 |
| 3. Time KWin spends drawing one frame (ms) | 42.2 / 96.8 / 117.1 |
| 3. Dropped frames per opening (60 Hz) | 4 / 6 / 6 of 2.2 drawn |
| 4. Letter typed to results visible (ms) | 56 / 105 / 154 |
| 5. Idle CPU added (% of one core) | +0.20 (0.20 with, 0.00 without) |
| 5. Memory added (MB) | +369 (571 with, 202 without) |
| Runs that did not work | 0 |
