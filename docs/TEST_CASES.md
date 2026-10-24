# Test Cases

Every expected value below was **worked out by hand first**, then written into the tests. The program's output is compared with these values; nothing in the program contains the answers.

Run everything with:

```bash
make test
```

Latest result:

```text
Algorithm unit tests: 207 passed, 0 failed
Command-line input tests: 31 passed, 0 failed
Monitor tests: 38 passed, 0 failed
Main menu integration tests: 11 passed, 0 failed
ALL TEST SUITES PASSED
```

Why 207 checks for 11 algorithm cases? For each scheduling case, *every* process's CT, TAT and WT is checked, as well as the Gantt chart and both averages, under both algorithms.

---

## 1. CPU scheduling (tests/test_algorithms.c)

Formulas: `TAT = CT − AT`, `WT = TAT − BT`.

### S1 — Multiple processes, all arrive at time 0 (convoy effect)

| Process | AT | BT |
|--|--|--|
| P1 | 0 | 24 |
| P2 | 0 | 3 |
| P3 | 0 | 3 |

**FCFS:** P1 0–24, P2 24–27, P3 27–30

| | CT | TAT | WT |
|--|--|--|--|
| P1 | 24 | 24 | 0 |
| P2 | 27 | 27 | 24 |
| P3 | 30 | 30 | 27 |
| Avg | | 81/3 = **27.00** | 51/3 = **17.00** |

**SJF:** P2 and P3 tie on burst 3 and on arrival 0, so input order puts P2 first. P2 0–3, P3 3–6, P1 6–30.

| | CT | TAT | WT |
|--|--|--|--|
| P1 | 30 | 30 | 6 |
| P2 | 3 | 3 | 0 |
| P3 | 6 | 6 | 3 |
| Avg | | 39/3 = **13.00** | 9/3 = **3.00** |

Shows the convoy effect: the one long job at the front makes FCFS waiting time almost 6× worse.
Input file: `tests/inputs/sched_all_at_zero.txt`

### S2 — Different arrival times

| Process | AT | BT |
|--|--|--|
| P1 | 0 | 7 |
| P2 | 2 | 4 |
| P3 | 4 | 1 |
| P4 | 5 | 4 |

| | FCFS | SJF |
|--|--|--|
| Gantt | P1 0–7, P2 7–11, P3 11–12, P4 12–16 | P1 0–7, P3 7–8, P2 8–12, P4 12–16 |
| CT (P1..P4) | 7, 11, 12, 16 | 7, 12, 8, 16 |
| TAT | 7, 9, 8, 11 | 7, 10, 4, 11 |
| WT | 0, 5, 7, 7 | 0, 6, 3, 7 |
| Avg TAT | 35/4 = **8.75** | 32/4 = **8.00** |
| Avg WT | 19/4 = **4.75** | 16/4 = **4.00** |

SJF reasoning: at t = 0 only P1 is ready. At t = 7, P3 has the shortest burst (1). At t = 8, P2 and P4 both have burst 4, so the earlier arrival (P2, at 2) wins.
The test also **runs FCFS a second time** on the same array to prove old results are reset.
Input file: `tests/inputs/sched_textbook.txt`

### S3 — Idle CPU periods, plus equal arrival times

| Process | AT | BT |
|--|--|--|
| P1 | 2 | 3 |
| P2 | 10 | 2 |
| P3 | 11 | 4 |
| P4 | 11 | 1 |

**FCFS:** IDLE 0–2, P1 2–5, IDLE 5–10, P2 10–12, P3 12–16, P4 16–17.
P3 and P4 both arrive at 11, so input order decides: P3 first.

| | CT | TAT | WT |
|--|--|--|--|
| P1 | 5 | 3 | 0 |
| P2 | 12 | 2 | 0 |
| P3 | 16 | 5 | 1 |
| P4 | 17 | 6 | 5 |
| Avg | | 16/4 = **4.00** | 6/4 = **1.50** |

**SJF:** IDLE 0–2, P1 2–5, IDLE 5–10, P2 10–12 (at t = 10 only P2 has arrived), P4 12–13 (burst 1 < 4), P3 13–17.

| | CT | TAT | WT |
|--|--|--|--|
| P1 | 5 | 3 | 0 |
| P2 | 12 | 2 | 0 |
| P3 | 17 | 6 | 2 |
| P4 | 13 | 2 | 1 |
| Avg | | 13/4 = **3.25** | 3/4 = **0.75** |

Input file: `tests/inputs/sched_idle.txt`

### S4 — Identical burst times, entered out of order

Entered as: P3 (AT 2, BT 3), P1 (AT 0, BT 3), P2 (AT 1, BT 3).

FCFS and SJF are the same: all bursts are equal, so SJF falls back to arrival time. Order P1 0–3, P2 3–6, P3 6–9.

| (input order) | CT | TAT | WT |
|--|--|--|--|
| P3 | 9 | 7 | 4 |
| P1 | 3 | 3 | 0 |
| P2 | 6 | 5 | 2 |
| Avg | | 15/3 = **5.00** | 6/3 = **2.00** |

Proves the scheduler uses *arrival time*, not the order you typed. The results table is still printed in input order.
Input file: `tests/inputs/sched_same_burst.txt`

### S5 — Single process arriving late

P1 (AT 5, BT 3): IDLE 0–5, P1 5–8 → CT 8, TAT 3, WT 0 for both algorithms.

---

## 2. Page replacement (tests/test_algorithms.c)

### P1 — Textbook string, 3 frames

`7 0 1 2 0 3 0 4 2 3 0 3 2 1 2 0 1 7 0 1` (20 references)

| | Hits | Faults |
|--|--|--|
| FIFO | 5 | **15** |
| LRU | 8 | **12** |

Steps checked individually:

| Step | Algorithm | Frames after | Result | Replaced | Reason |
|--|--|--|--|--|--|
| 1 | FIFO | 7 – – | FAULT | (empty frame) | Memory starts empty |
| 4 | FIFO | 2 0 1 | FAULT | 7 | 7 was loaded first |
| 5 | FIFO | 2 0 1 | HIT | – | 0 is in memory |
| 6 | FIFO | 2 3 1 | FAULT | 0 | Oldest load is 0 (step 2); the hit at step 5 doesn't count for FIFO |
| 6 | LRU | 2 0 3 | FAULT | 1 | Last uses: 2 at step 4, 0 at step 5, 1 at step 3 → 1 is least recent |
| 7 | LRU | 2 0 3 | HIT | – | LRU kept 0, FIFO didn't (FIFO faults here) |

Full step tables: `samples/paging_textbook_output.txt`.

### P2 — Different frame counts / Belady's anomaly

`1 2 3 4 1 2 5 1 2 3 4 5`

FIFO, 3 frames by hand:

```text
1F[1] 2F[1 2] 3F[1 2 3] 4F[4 2 3] 1F[4 1 3] 2F[4 1 2] 5F[5 1 2] 1H 2H 3F[5 3 2] 4F[5 3 4] 5H  → 9 faults
```

FIFO, 4 frames by hand:

```text
1F 2F 3F 4F 1H 2H 5F[5 2 3 4] 1F[5 1 3 4] 2F[5 1 2 4] 3F[5 1 2 3] 4F[4 1 2 3] 5F[4 5 2 3]  → 10 faults
```

| | 3 frames | 4 frames |
|--|--|--|
| FIFO hits / faults | 3 / **9** | 2 / **10** ← more frames, more faults |
| LRU hits / faults | 2 / 10 | 4 / 8 |

Input file: `tests/inputs/paging_belady.txt`

### P3–P5 — Repeated references and edge frame counts

| Case | Reference string | Frames | FIFO (hits/faults) | LRU (hits/faults) | Why |
|--|--|--|--|--|--|
| P3 | `1 1 1 1` | 2 | 3 / 1 | 3 / 1 | Only the first reference faults |
| P4 | `1 2 1 2` | 1 | 0 / 4 | 0 / 4 | One frame: every change of page faults |
| P5 | `1 2 3 1 2 3` | 5 | 3 / 3 | 3 / 3 | More frames than distinct pages: only the 3 compulsory faults. Last step frames `1 2 3 – –`. |

### P6 — FIFO and LRU pick different victims

`1 2 3 1 4`, 3 frames. Step 5: FIFO → frames `4 2 3` (replaced 1); LRU → frames `1 4 3` (replaced 2). Worked by hand in [CODE_EXPLANATION.md](CODE_EXPLANATION.md), Part 3.

### P7 — Repeated pages, comma input (tests/test_cli.sh)

`1,1,2,2,1,3,1`, 2 frames.

- **FIFO:** 1F 1H 2F 2H 1H 3F(replaces 1, the oldest load) 1F(replaces 2) → **3 hits, 4 faults**
- **LRU:** 1F 1H 2F 2H 1H(1 now most recent) 3F(replaces 2) 1H → **4 hits, 3 faults**

Input file: `tests/inputs/paging_repeated.txt`

Every paging test also checks that **hits + faults = number of references**.

---

## 3. Invalid and empty input (tests/test_cli.sh, tests/test_algorithms.c)

| Program | Input | Expected behaviour |
|--|--|--|
| both C programs | nothing at all (empty input / Ctrl+D) | Exit cleanly with status 0 |
| scheduler | menu choice `9`, `x` | "Invalid input. Enter a whole number from 0 to 3." and ask again |
| scheduler | process count `0`, `21`, `abc` | Rejected 3 times, then `1` accepted |
| scheduler | `P1 0` (missing burst) | Rejected |
| scheduler | `P1 0 0` (burst 0) | Rejected (burst must be ≥ 1) |
| scheduler | `P1 -1 5` (negative arrival) | Rejected |
| scheduler | `P1 0 5 9` (extra value) | Rejected |
| scheduler | `P1234567 0 5` (ID too long) | Rejected (max 6 characters) |
| scheduler | `P1 0 abc` | Rejected |
| scheduler | `P@ 0 5` (symbol in ID) | Rejected |
| scheduler | `P1 0 1001` (burst too large) | Rejected |
| scheduler | `P1` twice | "Process ID 'P1' is already used" |
| scheduler | 300-character line | "Input line is too long." and the program continues |
| scheduler | input ends halfway through the process list | Exit cleanly with status 0 |
| paging | empty reference string | "The reference string is empty." |
| paging | `1 2 x` | "'x' is not a page number from 0 to 99." |
| paging | `1 -2 3` | "'-2' is not a page number …" |
| paging | `1 100` | "'100' is not a page number …" |
| paging | 51 pages | "Too many pages. The maximum is 50." |
| paging | frames `0`, `11` | Rejected (must be 1–10) |
| paging | input ends before frame count | Exit cleanly |
| `parse_int` | `""`, `abc`, `12a`, `3.5`, `-1` (min 0), `101` (max 100), `99999999999999999999` | All return 0 (rejected) |
| main menu | `7`, `hello` | Rejected; `0` exits with "Goodbye." |
| main menu | program not built | "'scheduler' is not built yet. Run 'make' …" |

---

## 4. System monitor (tests/test_monitor.sh)

Real system values change every second, so we cannot hard-code them. Instead, the tests point `PROC_STAT` and `PROC_MEMINFO` at **fake files with known numbers**.

| Test | Input | Expected (by hand) |
|--|--|--|
| Simple CPU | `cpu 100 0 100 800 …` → `cpu 150 0 150 900 …` | Δtotal 200, Δidle 100 → **50.0** |
| iowait counts as idle | `cpu 200 50 100 600 50 0 0 0` → `cpu 290 50 130 660 60 5 5 0` | totals 1000→1200, idle 650→720 → busy 130/200 → **65.0** |
| Guest ignored | as Simple CPU but guest = 5000 | still **50.0** |
| Identical readings | same line twice | Error, no division by zero |
| Empty readings | `""` | Error |
| Missing `/proc/stat` | file doesn't exist | "CPU usage unavailable", status 1 |
| Memory | MemTotal 8192000, MemAvailable 2048000 kB | `8192000 2048000 6144000 75.0`; shown as 8000 / 6000 / 2000 MiB |
| No MemAvailable line | only MemTotal, MemFree | Error |
| Non-numeric value | `MemTotal: abc kB` | Error |
| Missing `/proc/meminfo` | — | "Memory information unavailable", status 1 |
| `ps` missing | empty `PATH` | "Process list unavailable" |
| `df` missing | empty `PATH` | "Disk usage unavailable" |
| Alerts (limits 80/80) | CPU 90.5, MEM 50 → `CPU`; 10/80.1 → `MEM`; 99/99 → `CPU+MEM`; 80/80 → `OK` (equal is not above); NA/NA → `OK` | as listed |
| Alert message | 90.5 | "ALERT: CPU usage 90.5% is above the 80% threshold" |
| Config: valid + invalid | `CPU_THRESHOLD=70`, `MEM_THRESHOLD=abc` | CPU 70, MEM stays 80 |
| Config: code injection | `CPU_THRESHOLD=$(touch …/hacked)` | File **not** created; value ignored |
| Config: out of range | `MEM_THRESHOLD=150` | Ignored |
| Save + load | 65 / 75 | Read back as 65 / 75 |
| CSV: 2 samples | fake meminfo | Header + 2 rows, 8 columns each, memory columns `75.0,6000,8000` |
| CSV: second run | 1 more sample | Appended, no second header (4 lines) |
| CSV: data unavailable | missing stat and meminfo | Row contains `NA,NA,NA,NA` |
| CSV: unwritable path | `/proc/oslab_cannot_write/test.csv` | "Cannot write to log file", status 1 |
| Real CPU | live `/proc/stat` | 0 ≤ value ≤ 100 |
| Real memory | live `/proc/meminfo` | MemTotal equals the total from `free -k` |

---

## 5. Integration (tests/test_integration.sh)

| Test | Expected |
|--|--|
| Main menu `0` | "Goodbye." |
| Empty input | Exits with "Goodbye." |
| Invalid choices | 2 "Invalid input" messages |
| Option 1 → memory → back | Monitor menu shown, "Total RAM" printed, back to main menu |
| Option 2 → FCFS `P1 0 3`, `P2 1 2` | Avg WT = (0 + 2) / 2 = **1.00** |
| Option 3 → LRU `1 2 1 3`, 2 frames | 1F 2F 1H 3F → **3 faults** |
| Programs not built | Helpful "Run 'make'" message |

---

## 6. Extra checks done during development

- **Second implementation:** all scheduling and paging cases were also calculated with a separate program written a different way (sorting for scheduling; a real queue and a recency list for paging). It gave the same results as the hand calculations and the C code.
- **Memory-error detection:** the programs and tests were built with `-fsanitize=address,undefined` and run on all test inputs plus the maximum sizes (20 processes with burst 1000; 50 references with 10 frames). No errors were reported.
- **The tests catch real bugs:** when the timestamp updates in `paging.c` were deliberately broken, 17 checks failed. A test suite that still passes on broken code would be useless.
- **Compiler warnings:** `-Wall -Wextra -pedantic` gives zero warnings.

---

## 7. Sample outputs

`samples/` contains real output saved from these runs:

| File | Content |
|--|--|
| `sched_textbook_output.txt` | S2, FCFS vs SJF |
| `sched_idle_output.txt` | S3, with IDLE blocks |
| `sched_same_burst_output.txt` | S4 |
| `sched_all_at_zero_output.txt` | S1 |
| `paging_textbook_output.txt` | P1, full step tables |
| `paging_belady_output.txt` | P2, 3 and 4 frames |
| `paging_repeated_output.txt` | P7 |
| `monitor_session_output.txt` | Monitor: CPU, memory, disk, CSV logging |
| `sample_system_log.csv` | 5 real measurements, 1 second apart |

To make them again:

```bash
./bin/scheduler < tests/inputs/sched_textbook.txt > samples/sched_textbook_output.txt
./bin/paging    < tests/inputs/paging_textbook.txt > samples/paging_textbook_output.txt
```
