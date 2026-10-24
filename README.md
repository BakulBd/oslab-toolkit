# OSLab Toolkit

A small Linux command-line project for **CSE 402 — Operating System Lab**. It combines:

1. **Linux System Monitor** (Bash): CPU usage, RAM, disk usage, running processes, CSV logging and threshold alerts, all using **real** data from `/proc`, `ps` and `df`.
2. **CPU Scheduling Simulator** (C): FCFS and non-preemptive SJF with completion, turnaround and waiting times, averages, and a text Gantt chart.
3. **Page Replacement Simulator** (C): FIFO and LRU with a step-by-step frame table, hits, faults and totals.

The simulators are **simulations only**: they calculate what an algorithm would do with your input and do not change how Linux schedules processes or manages memory.

## Quick start

```bash
make            # build bin/scheduler and bin/paging
bash oslab.sh   # start the main menu   (or: make run)
make test       # run all tests          → "ALL TEST SUITES PASSED"
```

Requirements: Linux, GCC, Make and Bash. No root access, no extra libraries. Details are in [docs/INSTALLATION.md](docs/INSTALLATION.md).

## Using it

```text
==========================================
        OSLab Toolkit  (CSE 402)
==========================================
1. Linux System Monitor        (real data)
2. CPU Scheduling Simulator    (simulation)
3. Page Replacement Simulator  (simulation)
0. Exit
```

### System monitor

Options: CPU usage, memory, disk, process list, save measurements to CSV (`logs/system_log.csv`), set alert thresholds (saved in `config/thresholds.conf`), and watch with alerts.

```text
CPU usage: 16.9%
Total RAM     : 15292 MiB
Used RAM      : 11625 MiB (76.0%)
Available RAM : 3666 MiB
[1/1] 2026-10-24 23:50:12  CPU: 14.0%  MEM: 76.4%  Status: CPU
  *** ALERT: CPU usage 14.0% is above the 5% threshold ***
```

### CPU scheduling

Enter one process per line as `ID ARRIVAL BURST`:

```text
Number of processes (1-20): 4
Process 1 (ID ARRIVAL BURST): P1 0 7
Process 2 (ID ARRIVAL BURST): P2 2 4
Process 3 (ID ARRIVAL BURST): P3 4 1
Process 4 (ID ARRIVAL BURST): P4 5 4

===== SJF (non-preemptive) =====
Gantt chart:
+--------+--------+--------+--------+
| P1     | P3     | P2     | P4     |
+--------+--------+--------+--------+
0        7        8        12       16

Process   Arrival  Burst  Completion  Turnaround  Waiting
P1              0      7           7           7        0
P2              2      4          12          10        6
P3              4      1           8           4        3
P4              5      4          16          11        7

Average turnaround time: 8.00
Average waiting time:    4.00
```

### Page replacement

```text
Page reference string (e.g. 7 0 1 2 0 3): 1 2 3 1 4
Number of frames (1-10): 3

===== LRU (Least Recently Used), 3 frames =====
Step  Page  | F1  F2  F3  | Result Replaced
1     1     | 1   -   -   | FAULT
2     2     | 1   2   -   | FAULT
3     3     | 1   2   3   | FAULT
4     1     | 1   2   3   | HIT
5     4     | 1   4   3   | FAULT  2
```

### Demo with sample inputs

```bash
./bin/scheduler < tests/inputs/sched_idle.txt       # idle CPU periods
./bin/paging    < tests/inputs/paging_belady.txt    # Belady's anomaly
```

## Project structure

```text
oslab.sh            main menu
Makefile            make / make run / make test / make clean
scripts/            Bash: common.sh, monitor_lib.sh, monitor.sh
src/                C: input.c, scheduling.c, scheduler_main.c, paging.c, paging_main.c (+ .h)
tests/              unit tests (C), input tests, monitor tests, integration tests, sample inputs
samples/            saved program output and a real CSV log
docs/               documentation (below)
config/             alert thresholds
```

## Documentation

| File | What's inside |
|------|---------------|
| [docs/PROJECT_OVERVIEW.md](docs/PROJECT_OVERVIEW.md) | Goals, architecture, real vs simulated, design decisions, limitations |
| [docs/INSTALLATION.md](docs/INSTALLATION.md) | Requirements, build, run, troubleshooting |
| [docs/CODE_EXPLANATION.md](docs/CODE_EXPLANATION.md) | Every module explained step by step, with hand-worked examples and exercises |
| [docs/OS_CONCEPTS.md](docs/OS_CONCEPTS.md) | The theory: processes, `/proc`, CPU counters, memory, scheduling, paging |
| [docs/TEST_CASES.md](docs/TEST_CASES.md) | Every test case with its hand calculation |
| [docs/VIVA_QUESTIONS.md](docs/VIVA_QUESTIONS.md) | 40 viva questions with answers and reasoning |

## Development history

The project was built in stages, one Git commit per stage (`git log --oneline`):

1. Project structure and main menu
2. Linux system monitor
3. FCFS and SJF
4. FIFO and LRU
5. Makefile and integration
6. Tests, samples and documentation
