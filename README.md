# OSLab Toolkit

CSE 402 Operating System Lab project. A menu based Linux tool with three parts:

1. System monitor (Bash): CPU usage, RAM, disk, running processes, CSV logging and threshold alerts. Reads live data from `/proc`, `ps` and `df`.
2. CPU scheduling simulator (Bash): FCFS, SJF, SRTF, Priority and Round Robin with completion, turnaround and waiting time, averages and a Gantt chart. Option 6 runs all five on the same input and compares them.
3. Page replacement simulator (Bash): FIFO, LRU and Optimal with a step by step frame table, hits and faults. Option 4 compares all three.

The two simulators only calculate results for the input you give. They do not touch the real Linux scheduler or memory manager.

## Run

Everything is written in Bash. It needs Linux with bash, awk, ps and df. No root access and nothing to compile.

```
bash oslab.sh      # or: make run
make test          # or: bash tests/run_tests.sh
```

## Main menu

```
==========================================
        OSLab Toolkit  (CSE 402)
==========================================
1. Linux System Monitor        (real data)
2. CPU Scheduling Simulator    (simulation)
3. Page Replacement Simulator  (simulation)
0. Exit
```

Scheduler input is one process per line as `ID ARRIVAL BURST`, for example `P1 0 7`. Priority scheduling (and the compare option) also asks for a priority, `P1 0 7 2`, where a lower number means higher priority. Round Robin asks for a time quantum.
Paging input is a reference string such as `7 0 1 2 0 3` (spaces or commas) and a frame count from 1 to 10.

Sample inputs are in `tests/inputs/`:

```
bash scripts/scheduler.sh < tests/inputs/sched_idle.txt
bash scripts/paging.sh    < tests/inputs/paging_belady.txt
```

## Files

```
oslab.sh        main menu
Makefile
scripts/        common.sh             shared input checks
                monitor.sh            system monitor menu, monitor_lib.sh
                scheduler.sh          scheduling menu, scheduling_lib.sh
                paging.sh             page replacement menu, paging_lib.sh
tests/          algorithm, input, monitor and menu tests, sample inputs
samples/        saved outputs and a CSV log
config/         alert thresholds
report/         lab report (LaTeX) and screenshots
```
