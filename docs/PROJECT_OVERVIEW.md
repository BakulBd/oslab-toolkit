# Project Overview — OSLab Toolkit

**Course:** CSE 402 — Operating System Lab
**Type:** Linux command-line application (C + Bash)

## 1. What the project is

OSLab Toolkit is one menu-driven program that combines three lab topics:

| # | Module | What it does | Data source |
|---|--------|--------------|-------------|
| 1 | Linux System Monitor | Shows CPU usage, RAM, disk usage and running processes; logs measurements to CSV; raises alerts when CPU or memory goes over a limit | **Real** data from this Linux computer (`/proc`, `ps`, `df`) |
| 2 | CPU Scheduling Simulator | Runs FCFS and non-preemptive SJF on processes you type in; prints a Gantt chart, completion, turnaround and waiting times | **Simulated** (numbers you enter) |
| 3 | Page Replacement Simulator | Runs FIFO and LRU on a page reference string; prints every step, hits, faults and totals | **Simulated** (numbers you enter) |

### Real vs simulated — an important distinction

- The **monitor** reads what the Linux kernel reports *right now*. If you run it twice, you get different numbers because the system is changing.
- The **simulators** never touch the real kernel. The Linux scheduler and Linux memory manager keep doing their own work. Our C programs only *calculate what would happen* under FCFS, SJF, FIFO or LRU for the input you give. The same input always gives the same output.

The program prints this reminder in each simulator menu.

## 2. Why these languages

| Language | Used for | Reason |
|----------|----------|--------|
| **Bash** | Main menu, system monitor, test scripts | Linux already exposes system information as text files (`/proc`) and commands (`ps`, `df`). The shell is the natural tool for reading text and running commands. |
| **C** | Scheduling and paging algorithms | The algorithms are about arrays, structs, loops and exact integer arithmetic. C is the language the OS course uses and the language Linux itself is written in. |
| **awk** (inside Bash) | Decimal arithmetic for CPU %, memory % | Bash can only do whole-number arithmetic. |
| **Make** | Building and testing | One command (`make`) compiles everything with the same flags. |

## 3. How the parts fit together

```text
                 bash oslab.sh  (main menu)
                        |
     +------------------+-------------------+
     |                  |                   |
 scripts/monitor.sh   bin/scheduler       bin/paging
 (Bash menu)          (C program)         (C program)
     |                  |                   |
 scripts/             src/scheduler_main.c src/paging_main.c   <- menus and input
 monitor_lib.sh       src/scheduling.c     src/paging.c        <- algorithms
     |                       \               /
 /proc/stat              src/input.c (shared safe input reading)
 /proc/meminfo
 ps, df
     |
 logs/system_log.csv   config/thresholds.conf
```

Each module can also be run on its own:

```bash
bash scripts/monitor.sh
./bin/scheduler
./bin/paging
```

## 4. Folder structure

```text
oslab-toolkit/
├── oslab.sh                 Main menu (start here)
├── Makefile                 Build, run, test, clean
├── README.md                Quick start
├── config/thresholds.conf   Saved CPU/memory alert limits
├── scripts/
│   ├── common.sh            read_number: safe menu/number input for Bash
│   ├── monitor_lib.sh       Monitor functions (CPU, memory, disk, processes, CSV, alerts)
│   └── monitor.sh           Monitor menu
├── src/
│   ├── input.c / input.h    Safe line and number reading for C
│   ├── scheduling.c / .h    FCFS and SJF algorithm, Gantt chart, printing
│   ├── scheduler_main.c     Scheduler menu and process input
│   ├── paging.c / .h        FIFO and LRU algorithm, printing
│   └── paging_main.c        Paging menu and reference-string input
├── tests/
│   ├── run_tests.sh         Runs every test suite (used by `make test`)
│   ├── test_algorithms.c    C unit tests with hand-calculated expected values
│   ├── test_cli.sh          Valid, invalid and empty input fed to the programs
│   ├── test_monitor.sh      Monitor tests using fake /proc files
│   ├── test_integration.sh  Main menu starts each module correctly
│   ├── test_helpers.sh      check_equal / check_contains helpers
│   └── inputs/              Sample input files (also good for demos)
├── samples/                 Saved program output and a real CSV log
├── docs/                    This documentation
├── bin/                     Compiled programs (created by make, not in Git)
└── logs/                    CSV logs you create (not in Git)
```

## 5. Main design decisions

1. **One loop per topic, not one per algorithm.** FCFS and SJF share `run_schedule()`; only the "who runs next" comparison differs. FIFO and LRU share `run_paging()`; only "update the timestamp on a hit" differs. Less duplicated code means fewer places for bugs and a clearer explanation of how the algorithms differ.
2. **Calculation is separate from printing.** `run_schedule()` and `run_paging()` only calculate and store results in structs. Separate functions print them. This is what lets the unit tests check the numbers directly.
3. **Every input is validated.** Numbers are checked for format and range; invalid input is rejected with a message and you are asked again. End of input (Ctrl+D) exits cleanly.
4. **No user text is ever executed.** Menu choices go through `case`/`switch`. The config file is *parsed* with `grep`/`cut`, never `source`d.
5. **No root needed.** `/proc/stat`, `/proc/meminfo`, `ps` and `df` are readable by normal users. Nothing uses `sudo`.
6. **Testable monitor.** File paths such as `PROC_STAT` can be replaced by test files with known values, so CPU % and memory % can be checked against hand calculations.

## 6. Limitations (be ready to discuss these in the viva)

- **Only two scheduling algorithms**, both non-preemptive. Round Robin, priority scheduling and preemptive SJF (SRTF) are not included. Context-switch time is taken as zero, and each process has a single CPU burst with no I/O.
- **Only FIFO and LRU** page replacement. Optimal is explained in [OS_CONCEPTS.md](OS_CONCEPTS.md) but not implemented. Every page is assumed to be the same size, and there is one process with a fixed number of frames.
- **LRU uses timestamps**, which is easy to understand. Real hardware cannot afford a timestamp on every memory access; real systems use approximations such as the clock (second-chance) algorithm.
- **Size limits:** at most 20 processes, times from 0 to 1000, at most 50 page references, page numbers 0–99, and 1–10 frames. Long Gantt charts can wrap in a narrow terminal.
- **Monitor accuracy:** CPU % is an average over the measuring interval (1 s by default), not an instant value. The `%CPU` column from `ps` is an average over each process's whole lifetime. "Used memory" is `MemTotal − MemAvailable`; other tools may define it a little differently.
- **Linux only.** It needs `/proc`, GNU `ps` and `df`. It will not work on macOS or plain Windows (WSL works).
- **Piping a whole session into `oslab.sh`:** the C programs read input in blocks when it comes from a pipe. A single script that drives the main menu *and* a C module may lose the lines meant for the main menu afterwards. Typing by hand is not affected, and the tests run each C program directly.
