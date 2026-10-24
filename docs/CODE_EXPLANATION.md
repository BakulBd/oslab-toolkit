# Code Explanation

This document explains the code module by module. Each module follows the same 8 points:

1. What problem does it solve?
2. Which OS concept does it demonstrate?
3. How does it work?
4. Why was this approach selected?
5. A small example worked by hand
6. Important functions and variables
7. Common mistakes and debugging
8. Viva questions for this module

Theory (what a process is, what a page fault is, and so on) is in [OS_CONCEPTS.md](OS_CONCEPTS.md).

---

## Part 0 — Shared pieces

### Main menu: `oslab.sh`

- `PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"` finds the folder the script lives in. This means `bash oslab.sh` works no matter which directory you start it from.
- `source scripts/common.sh` loads the shared `read_number` function into this script.
- The `case "$NUMBER" in 1) ... ;; 2) ... ;; esac` block decides what to run. Only the fixed choices 0–3 can do anything; whatever the user types is never run as a command.
- `run_program scheduler` checks that `bin/scheduler` exists and is executable (`[ -x ... ]`). If not, it tells you to run `make` instead of crashing.
- The monitor is started with `bash scripts/monitor.sh` (a *child process*), so when it finishes you return to the main menu.

### Safe input in Bash: `read_number` (scripts/common.sh)

```bash
if [[ "$input" =~ ^(0|[1-9][0-9]{0,5})$ ]] && (( input >= min && input <= max )); then
```

- `read -r input` reads one line. `-r` keeps backslashes literal. Leading and trailing spaces are removed automatically.
- The regular expression accepts only `0`, or a number that doesn't start with `0` and has at most 6 digits. This rejects `abc`, `-1`, `3.5`, `1e2` and `007`. Leading zeros are rejected because Bash arithmetic would read `08` as an invalid *octal* (base-8) number.
- If `read` fails (end of input) and nothing was typed, the function returns 1 and the caller leaves its menu.
- The result goes into the global variable `NUMBER`. We cannot use `result=$(read_number ...)` because the prompt is printed to standard output too and would be captured along with the number.

### Safe input in C: `src/input.c`

| Function | What it does |
|----------|--------------|
| `read_line(prompt, buf, size)` | Prints the prompt, reads one line with `fgets` (which never writes past `size`), removes the newline and trailing spaces. If the line is too long, it throws away the rest and returns an empty line, which the caller then treats as invalid. Returns 0 at end of input. |
| `parse_int(text, min, max, &value)` | Converts text with `strtol`. It rejects input when no digits were read (`end == text`), when characters are left over (`*end != '\0'`, e.g. `12a`), when the number is too big for a `long` (`errno == ERANGE`), or when it is outside `min..max`. |
| `read_int(prompt, min, max, &value)` | Repeats `read_line` + `parse_int` until the number is valid or input ends. |

**Why not `scanf("%d")`?** `scanf` leaves bad characters in the input buffer, which easily causes infinite loops. It also accepts `12abc` as 12, and has undefined behaviour on overflow. Reading a whole line and then checking it is safer and easier to reason about.

---

## Part 1 — Linux System Monitor

Files: `scripts/monitor_lib.sh` (functions), `scripts/monitor.sh` (menu).

### 1. What problem does it solve?

It answers "what is my computer doing right now?": how busy the CPU is, how much RAM is used and available, how full the disks are, and which processes are running. It can also record these values over time in a CSV file and warn you when CPU or memory goes over a limit you set.

### 2. Which OS concept does it demonstrate?

- The kernel keeps **accounting information** about CPU time and memory, and shares it with user programs through the **`/proc` virtual file system**.
- **Processes** and their states (`ps`).
- **File systems** and storage (`df`).
- **Shell scripting** as a way to automate system administration tasks.
- The difference between **RAM** (temporary working memory) and **disk** (permanent storage).

### 3. How does it work?

**CPU usage.** The first line of `/proc/stat` looks like this:

```text
cpu  591985 575 174709 45429824 12692 0 5003 0 0 0
     user   nice system idle   iowait irq softirq steal guest guest_nice
```

Each number is the **total time since boot** that all CPUs together spent in that state, counted in small units called *clock ticks* (usually 1/100 s). These are running totals: they only ever grow. So **one reading cannot tell you the current usage**; it only says how the CPU was used on average since boot. To get the current usage:

1. Read the line (reading A).
2. Wait 1 second.
3. Read it again (reading B).
4. Calculate:

```text
total   = user + nice + system + idle + iowait + irq + softirq + steal
idle    = idle + iowait
Δtotal  = totalB − totalA
Δidle   = idleB  − idleA
CPU %   = (Δtotal − Δidle) / Δtotal × 100
```

`guest` and `guest_nice` are **not** added, because the kernel already includes them inside `user` and `nice`. Adding them would count the same time twice. `iowait` counts as idle: the CPU had nothing to run while waiting for the disk.

**Memory.** `/proc/meminfo` has lines like `MemTotal: 15659356 kB` and `MemAvailable: 5172952 kB`.

- **Total** = `MemTotal`
- **Available** = `MemAvailable`, the kernel's estimate of how much memory new programs could use without swapping. It includes free memory plus cache the kernel can drop.
- **Used** = `MemTotal − MemAvailable`
- Values are divided by 1024 to show MiB.

We do not use `MemFree`. Linux deliberately fills "free" memory with disk cache, so `MemFree` looks alarmingly small even on an idle machine.

**Disk.** `df -h` lists mounted file systems with size, used, available and use %. We hide virtual file systems (`tmpfs`, `devtmpfs`, `squashfs`, `efivarfs`, `overlay`), which live in RAM rather than on a disk. For CSV logging, `df -P /` gives the root file system in a fixed (POSIX) format, and `awk` extracts the use % column.

**Processes.** `ps -eo pid,ppid,user,stat,%cpu,%mem,comm --sort=-%cpu | head -n 16` lists every process (`-e`) with the chosen columns, sorted by CPU (highest first), and shows the header plus the top 15. The total count comes from `ps -e --no-headers | wc -l`.

**CSV logging and alerts.** `monitor_loop interval count save|nosave` repeats this loop:

1. `take_sample` measures CPU over the interval (the waiting time *is* the CPU measurement window), then reads memory, disk and process count into `SAMPLE_*` variables. Anything that cannot be read becomes `NA`.
2. It prints one line, plus an alert line for any value above its threshold.
3. In `save` mode it appends one CSV row.

Menu option 5 (log) and option 7 (watch) both use this same loop; the only difference is `save` vs `nosave`.

CSV format:

```text
timestamp,cpu_percent,mem_used_percent,mem_used_mib,mem_total_mib,disk_root_percent,process_count,alert
2026-10-24 23:56:10,12.1,78.5,11997,15292,10,453,OK
```

The header is written only when the file is new or empty, so later runs add rows to the same file.

**Thresholds** are stored in `config/thresholds.conf`:

```text
CPU_THRESHOLD=80
MEM_THRESHOLD=80
```

`load_thresholds` reads each value with `grep` + `cut` and accepts it only if it is a whole number from 1 to 100. It never uses `source`, because `source` would *run* the file as Bash code: a line like `CPU_THRESHOLD=$(rm -rf ~)` would be executed. With `grep`/`cut` it is just text that fails validation.

### 4. Why was this approach selected?

- `/proc` is the kernel's own interface: no extra packages, no root, and it is exactly the OS concept the course teaches.
- Bash + standard tools (`grep`, `awk`, `ps`, `df`) is how real Linux administrators write monitoring scripts.
- `awk` is used only where decimal maths is needed.
- Splitting the code into `monitor_lib.sh` (functions only) and `monitor.sh` (menu) means the tests can `source` the functions and call them with fake `/proc` files.
- Writing `NA` instead of stopping keeps a long logging run going even if one reading fails.

### 5. Example by hand

Two readings of `/proc/stat`, 1 second apart:

```text
A: cpu 100 0 100 800 0 0 0 0 0 0
B: cpu 150 0 150 900 0 0 0 0 0 0
```

| | user | nice | system | idle | iowait | total | idle+iowait |
|--|--|--|--|--|--|--|--|
| A | 100 | 0 | 100 | 800 | 0 | 1000 | 800 |
| B | 150 | 0 | 150 | 900 | 0 | 1200 | 900 |

Δtotal = 200, Δidle = 100, busy = 100, so **CPU = 100 / 200 × 100 = 50.0 %**.

Memory: `MemTotal = 8192000 kB`, `MemAvailable = 2048000 kB`
→ used = 6144000 kB → 6144000 / 8192000 = **75.0 %** → 8000 MiB total, 6000 MiB used, 2000 MiB available.

Both examples are automatic tests in `tests/test_monitor.sh`.

### 6. Important functions and variables

| Name | Purpose |
|------|---------|
| `PROC_STAT`, `PROC_MEMINFO` | Paths to read; default `/proc/...`, changed by the tests |
| `LOG_FILE`, `CONFIG_FILE` | Where CSV and thresholds are saved |
| `read_cpu_line` | Prints the `cpu ` line of `/proc/stat`; fails if the file can't be read |
| `cpu_percent_between A B` | The formula above, done in `awk`. Exits with an error if Δtotal ≤ 0 (prevents dividing by zero). |
| `get_cpu_usage seconds` | Read → sleep → read → `cpu_percent_between` |
| `read_meminfo_kb Key` | Value of one `/proc/meminfo` line, checked to be a whole number |
| `get_memory_stats` | Prints `total available used percent` |
| `show_disk_usage`, `get_root_disk_percent` | `df` output; first checks the command exists (`command -v df`) |
| `count_processes`, `show_processes` | `ps` output; first checks the command exists |
| `CPU_THRESHOLD`, `MEM_THRESHOLD` | Alert limits (default 80) |
| `load_thresholds`, `save_thresholds` | Read and write the config file safely |
| `is_above value limit` | True only if `value` is a number and is greater than `limit` |
| `alert_status cpu mem` | Prints `OK`, `CPU`, `MEM` or `CPU+MEM` |
| `take_sample`, `monitor_loop` | One measurement, and the repeated logging/watching loop |

### 7. Common mistakes and debugging

| Mistake | Why it is wrong | How we avoid it |
|---------|-----------------|-----------------|
| Taking one `/proc/stat` reading as "CPU %" | Gives the average since boot, not current use | Two readings and a difference |
| Adding `guest` columns to the total | Counts time twice | Only fields 2–9 are summed |
| Using `MemFree` as "free memory" | Ignores cache that can be freed | `MemAvailable` |
| Comparing `85.3 > 80` in Bash with `[ ]` | `[ ]` and `(( ))` only handle whole numbers | `awk` does the comparison |
| Comparing `"NA" > 80` in awk | awk compares as *text*, and `"N" > "8"` is true | `is_above` first checks the value is a number |
| Dividing by zero if the two readings are equal | Crash or nonsense value | `if (total_change <= 0) exit 1` |
| `source config/thresholds.conf` | Runs any code inside the file | Parse with `grep`/`cut` |
| Unquoted variables (`$LOG_FILE`) | Breaks on paths with spaces | Every variable is quoted |

Debugging tips:
- Run `bash -x scripts/monitor.sh` to see every command as it runs.
- Run `head -1 /proc/stat` and `grep Mem /proc/meminfo` by hand and compare with the program.
- Compare memory with `free -k` (the test suite does this automatically for the total).
- Test a single function: `source scripts/monitor_lib.sh; get_memory_stats`.

### 8. Viva questions for this module

- *Why do you read `/proc/stat` twice?* Its values are totals since boot. Usage is the change over a time interval, so two readings are needed.
- *Why use `MemAvailable` instead of `MemFree`?* Linux uses spare RAM as disk cache. That cache can be freed when a program needs memory, so it counts as available even though it is not "free".
- *Does the monitor need root?* No. `/proc/stat`, `/proc/meminfo`, `ps` and `df` are readable by every user.
- *Why does the `%CPU` from `ps` differ from our CPU %?* `ps` shows each process's CPU time divided by how long it has existed (a lifetime average). Ours is the whole system over the last interval.

More questions are in [VIVA_QUESTIONS.md](VIVA_QUESTIONS.md).

---

## Part 2 — CPU Scheduling Simulator (FCFS and SJF)

Files: `src/scheduling.h`, `src/scheduling.c` (algorithm and printing), `src/scheduler_main.c` (menu and input).

### 1. What problem does it solve?

When several processes are ready to run, the OS must decide which one gets the CPU next. Different rules give different waiting times. This module lets you type in a set of processes and see exactly what FCFS and SJF would do: the order (Gantt chart), when each process finishes, and how long each one waited.

### 2. Which OS concept does it demonstrate?

**CPU scheduling** by the short-term scheduler: non-preemptive scheduling, arrival time, burst time, idle CPU time, and the performance measures completion time, turnaround time and waiting time.

### 3. How does it work?

Both algorithms are **non-preemptive**: once a process starts, it runs until it is finished.

```text
time = 0
while some process is not finished:
    look only at processes that have arrived (arrival <= time) and are not finished
    if none:
        the CPU is IDLE until the earliest remaining arrival → add an IDLE block, jump time forward
    else:
        choose one:
            FCFS → the earliest arrival time
            SJF  → the smallest burst time (if equal: earliest arrival)
            if still equal → the one entered first
        run it: add a Gantt block from time to time + burst
        time = time + burst
        completion = time
        turnaround = completion − arrival
        waiting    = turnaround − burst
```

**Tie-breaking rules:**

| Algorithm | 1st rule | 2nd rule | 3rd rule |
|-----------|----------|----------|----------|
| FCFS | earliest arrival | — | input order |
| SJF | shortest burst | earliest arrival | input order |

Input order works automatically: `pick_next` scans from index 0 upwards and replaces its current best only when it finds a *strictly* better process, so on a full tie the earlier-entered process stays.

**Idle time:** if at the current time no unfinished process has arrived, the CPU has nothing to do. The program adds an `IDLE` block and jumps to the next arrival. Without this, a process arriving at time 10 could be shown "starting" at time 5, which is wrong.

### 4. Why was this approach selected?

- **One shared loop.** The only difference between FCFS and SJF is the comparison in `runs_before()`. Seeing that line makes the difference between the algorithms obvious, and it avoids two copies of the same loop.
- **Simulating clock time** (rather than sorting the list once) handles late arrivals and idle gaps correctly. Just sorting by burst time would be *wrong* for SJF, because a short job that arrives later cannot run before it has arrived.
- **A simple linear scan** (O(n²) overall) is fast enough for 20 processes and easier to explain than a priority queue.
- **Results go into structs** (`Process`, `Gantt`) and are printed separately, so tests can check the numbers.

### 5. Example by hand

| Process | Arrival | Burst |
|---------|---------|-------|
| P1 | 0 | 7 |
| P2 | 2 | 4 |
| P3 | 4 | 1 |
| P4 | 5 | 4 |

**FCFS:** order of arrival P1, P2, P3, P4.

```text
| P1     | P2     | P3     | P4     |
0        7        11       12       16
```

| | CT | TAT = CT − AT | WT = TAT − BT |
|--|--|--|--|
| P1 | 7 | 7 − 0 = 7 | 7 − 7 = 0 |
| P2 | 11 | 11 − 2 = 9 | 9 − 4 = 5 |
| P3 | 12 | 12 − 4 = 8 | 8 − 1 = 7 |
| P4 | 16 | 16 − 5 = 11 | 11 − 4 = 7 |
| **Avg** | | **35 / 4 = 8.75** | **19 / 4 = 4.75** |

**SJF (non-preemptive):**
- t = 0: only P1 has arrived → P1 runs 0–7. P3 arrives at 4 with burst 1, but P1 is not interrupted (non-preemptive).
- t = 7: ready are P2 (4), P3 (1), P4 (4). Shortest is P3 → runs 7–8.
- t = 8: P2 (4) and P4 (4) tie on burst. P2 arrived earlier (2 < 5) → P2 runs 8–12, then P4 12–16.

```text
| P1     | P3     | P2     | P4     |
0        7        8        12       16
```

| | CT | TAT | WT |
|--|--|--|--|
| P1 | 7 | 7 | 0 |
| P2 | 12 | 10 | 6 |
| P3 | 8 | 4 | 3 |
| P4 | 16 | 11 | 7 |
| **Avg** | | **32 / 4 = 8.00** | **16 / 4 = 4.00** |

SJF lowers the average waiting time from 4.75 to 4.00. Check it yourself: `./bin/scheduler < tests/inputs/sched_textbook.txt`.

### 6. Important functions and variables

| Name | Purpose |
|------|---------|
| `Process` struct | `id`, `arrival`, `burst` (input) and `completion`, `turnaround`, `waiting`, `done` (results) |
| `Slot` / `Gantt` structs | One Gantt block (`id`, `start`, `end`) and the list of blocks. Max `2 × MAX_PROCESSES` blocks, because there is at most one idle gap before each process. |
| `FCFS`, `SJF` | Algorithm codes (1 and 2), which also match the menu numbers |
| `run_schedule(p, n, algorithm, &chart)` | The main loop shown above |
| `reset_processes` | Clears old results, so the same array can be run with FCFS and then SJF |
| `runs_before(a, b, algorithm)` | **The only line that differs between FCFS and SJF** |
| `pick_next(p, n, time, algorithm)` | Index of the next process, or −1 if nobody has arrived |
| `earliest_waiting_arrival` | Where the idle period ends |
| `add_slot` | Adds a block to the Gantt chart |
| `compute_averages` | One loop for both averages, using `(double)` so 35 / 4 gives 8.75 rather than 8 |
| `print_schedule`, `print_gantt`, `print_table` | Output only; they don't calculate anything |
| `parse_process` (scheduler_main.c) | Splits `P1 0 5` with `strtok` and checks each part |
| `is_valid_id`, `id_already_used` | ID is 1–6 letters/digits and unique |

### 7. Common mistakes and debugging

| Mistake | Result | Correct approach |
|---------|--------|------------------|
| Starting the first process at time 0 even if it arrives at 2 | Negative or wrong waiting times | IDLE block, then jump to the arrival time |
| SJF by sorting all processes by burst only | A process "runs" before it has arrived | Only choose among processes with `arrival <= time` |
| Calculating `WT = start − arrival` but storing the wrong start | Wrong averages | Here `WT = TAT − BT`, which is correct for non-preemptive scheduling |
| Integer division for averages | 8.75 shown as 8 | Cast to `double` |
| Forgetting to reset `done` between runs | The second algorithm finds every process already finished | `reset_processes()` |
| Changing tie rules accidentally (`<=` instead of `<`) | The later-entered process wins ties | Strict `<` in `runs_before` |

Debugging: work the example by hand on paper first, then compare the Gantt chart. If they differ, add a temporary `printf("time=%d next=%d\n", time, next);` inside `run_schedule`. Run `make test` after every change.

### 8. Viva questions for this module

- *Is your SJF preemptive?* No. A running process always finishes its burst. The preemptive version is called SRTF (Shortest Remaining Time First).
- *How do you handle a process arriving after time 0?* It is not considered until `time >= arrival`. If nothing is ready, the CPU is shown as IDLE.
- *What happens when two processes have the same burst in SJF?* The one that arrived earlier runs first. If they also arrived at the same time, the one entered first runs first.
- *Does this program schedule real Linux processes?* No. It only calculates the order. Linux uses its own scheduler (EEVDF, previously CFS) inside the kernel.

---

## Part 3 — Page Replacement Simulator (FIFO and LRU)

Files: `src/paging.h`, `src/paging.c` (algorithm and printing), `src/paging_main.c` (menu and input).

### 1. What problem does it solve?

A process uses more pages than fit in its physical memory frames. When it needs a page that isn't in memory (a **page fault**) and all frames are full, the OS must choose a page to remove. This module shows step by step what FIFO and LRU would remove, and counts hits and faults so you can compare them.

### 2. Which OS concept does it demonstrate?

**Virtual memory and demand paging:** pages, frames, page hits, page faults, page replacement algorithms, and Belady's anomaly.

### 3. How does it work?

Each frame stores a page number (or `EMPTY` = −1) and a **stamp** (a step number).

```text
for each reference page at step t:
    if page is already in a frame:         → HIT
        LRU only: stamp[that frame] = t    (it was just used)
    else:                                  → FAULT
        if there is an empty frame, use it
        else use the frame with the smallest stamp (the victim)
        put page there, stamp = t
    save a copy of the frames for printing
```

- **FIFO:** the stamp is set only when a page is **loaded**, so the smallest stamp is the page that **came in first**.
- **LRU:** the stamp is also refreshed on every **hit**, so the smallest stamp is the page **used longest ago**.

That is the whole difference: one `if (algorithm == LRU)` line.

### 4. Why was this approach selected?

- One shared function for both algorithms, so the difference is visible in a single line.
- Timestamps are easy to trace on paper: write the stamp under each frame.
- FIFO could also be done with a circular pointer, and LRU with a stack (list). Timestamps give both with the same code.
- Each step is stored in a `Step` struct (page, hit, replaced, frames) so the table can be printed and the tests can check any single step.

### 5. Example by hand

Reference string `1 2 3 1 4`, 3 frames. Stamps are shown in brackets.

**FIFO**

| Step | Page | F1 | F2 | F3 | Result |
|--|--|--|--|--|--|
| 1 | 1 | 1[0] | – | – | FAULT |
| 2 | 2 | 1[0] | 2[1] | – | FAULT |
| 3 | 3 | 1[0] | 2[1] | 3[2] | FAULT |
| 4 | 1 | 1[0] | 2[1] | 3[2] | HIT (FIFO doesn't change the stamp) |
| 5 | 4 | **4[4]** | 2[1] | 3[2] | FAULT, smallest stamp is 1[0] → **1 replaced** |

**LRU**

| Step | Page | F1 | F2 | F3 | Result |
|--|--|--|--|--|--|
| 1–3 | | 1[0] | 2[1] | 3[2] | 3 FAULTs |
| 4 | 1 | 1**[3]** | 2[1] | 3[2] | HIT, stamp refreshed to 3 |
| 5 | 4 | 1[3] | **4[4]** | 3[2] | FAULT, smallest stamp is 2[1] → **2 replaced** |

Both have 4 faults and 1 hit, but they remove different pages. This exact case is unit test P6.

### 6. Important functions and variables

| Name | Purpose |
|------|---------|
| `MAX_FRAMES` (10), `MAX_REFS` (50), `MAX_PAGE` (99), `EMPTY` (−1) | Limits and the "no page" marker |
| `frames[]`, `stamp[]` | Current memory contents and their timestamps (local to `run_paging`) |
| `Step` struct | `page`, `hit` (1/0), `replaced` (victim page or `EMPTY`), `frames[]` copy |
| `PagingResult` struct | All steps plus `hits`, `faults`, `frame_count` |
| `run_paging(refs, n, frames, algorithm, &result)` | The loop above |
| `find_page` | Index of a page in the frames, or −1 → decides HIT or FAULT |
| `choose_frame` | Returns the first empty frame; if none, the frame with the smallest stamp |
| `print_paging`, `print_step` | The step table and totals (hit ratio = hits / references × 100) |
| `parse_references` (paging_main.c) | Splits on spaces/commas with `strtok`; each page must be 0–99; at most 50 |

### 7. Common mistakes and debugging

| Mistake | Result | Correct approach |
|---------|--------|------------------|
| Updating the stamp on hits for FIFO too | FIFO behaves like LRU | Only LRU updates on hit |
| Not updating the stamp on hits for LRU | LRU behaves like FIFO | `stamp[slot] = t` on hit |
| Replacing a page while empty frames remain | Extra, wrong replacements | `choose_frame` returns an empty frame first |
| Counting the first loads as non-faults | Too few faults | Loading a page into an empty frame is still a fault (a *compulsory* or *cold* miss) |
| Forgetting `hits + faults = references` | Hides counting errors | The tests check this every time |
| Expecting more frames to always mean fewer FIFO faults | Wrong for Belady's string | Belady's anomaly (see OS_CONCEPTS) |

Debugging: write the frame table by hand with stamps, run the program on the same input, and find the first row that differs.

### 8. Viva questions for this module

- *Why is the first reference always a fault?* Memory starts empty, so the page has to be loaded. This is called a compulsory miss.
- *How does your LRU know which page was least recently used?* Every frame has a stamp holding the step when it was last used. The smallest stamp is the least recently used page.
- *Can FIFO get worse with more frames?* Yes, with some reference strings: Belady's anomaly. Our test with `1 2 3 4 1 2 5 1 2 3 4 5` gives 9 faults with 3 frames and 10 with 4. LRU never does this.

---

## Part 4 — Makefile and tests

### Makefile

```make
bin/scheduler: $(SCHEDULER_SRC) $(HEADERS)
	@mkdir -p bin
	$(CC) $(CFLAGS) -o $@ $(SCHEDULER_SRC)
```

- **Target** `bin/scheduler`; **prerequisites** are the source and header files; the **recipe** is the gcc command (it must start with a TAB).
- `$@` means "the target name".
- Make compares file times and rebuilds only when a prerequisite is newer than the target.
- `.PHONY: all run test clean` tells Make these names are commands, not files.
- `input.c` is listed in both programs. It is written once and compiled into both, which is how code is reused in C without copying it.

### Tests

| File | What it checks |
|------|----------------|
| `tests/test_algorithms.c` | Calls `run_schedule` and `run_paging` directly and compares *every* CT/TAT/WT, every Gantt block, averages, hits/faults and selected steps against hand-calculated values. Also tests `parse_int`. |
| `tests/test_cli.sh` | Runs the real programs with input files and bad input (letters, negatives, out of range, duplicates, empty input, very long lines). |
| `tests/test_monitor.sh` | Uses fake `/proc/stat` and `/proc/meminfo` files with known numbers, missing files, missing `ps`/`df`, a dangerous config file, and an unwritable CSV path. |
| `tests/test_integration.sh` | The main menu opens each module and returns. |
| `tests/run_tests.sh` | Runs all of them; `make test` calls it. |

Details of every test case are in [TEST_CASES.md](TEST_CASES.md).

---

## Part 5 — Exercises to try yourself

**Stage 1: menu**
1. Predict whether `3.5`, `1e2`, ` 2 ` and an empty line are accepted by the main menu, then try them.
2. Add a dummy menu option 4 that prints the date (`date`). Remember to change the range `0 3` to `0 4`.

**Stage 2: monitor**
1. Run `head -1 /proc/stat`, wait 5 s, run it again, and calculate CPU % by hand with the formula.
2. Start a busy process with `yes > /dev/null &`, use option 7 with a 20 % CPU threshold, watch the alert, then stop it with `kill %1`.
3. Log 10 samples at 2 s and open the CSV in a spreadsheet program. Make a line chart of `cpu_percent`.

**Stage 3: scheduling**
1. Work out `P1 1 6`, `P2 0 8`, `P3 2 2` by hand for FCFS and SJF, then check with option 3.
2. In `runs_before`, change `a->arrival < b->arrival` to `a->arrival > b->arrival`. Predict which tests fail, run `make test`, then undo the change.
3. Find an input where FCFS and SJF give the *same* averages, and explain why.

**Stage 4: page replacement**
1. Do `1 2 3 1 4` with 3 frames by hand for FIFO and LRU (answer in Part 3, section 5).
2. Run `1 2 3 4 1 2 5 1 2 3 4 5` with FIFO at 3 and 4 frames. Explain Belady's anomaly in your own words.
3. Delete the line `stamp[slot] = t;` inside the HIT branch, run `make test`, and explain why the LRU tests now fail.

**Stage 5–6: build and test**
1. `touch src/paging.c && make` — which programs are rebuilt, and why?
2. Add your own scheduling test case to `tests/test_algorithms.c` with values you calculated by hand.
