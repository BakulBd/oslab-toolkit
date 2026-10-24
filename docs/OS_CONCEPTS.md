# Operating System Concepts Used in This Project

This is the theory behind the code. Each section ends with **"In our project"** so you can connect the idea to something you can show.

---

## 1. Operating system basics

### What is an operating system?

An operating system is the software that manages the computer's hardware (CPU, memory, disks, devices) and gives programs a safe, simple way to use it. It has two main jobs:

1. **Resource manager:** decides who gets the CPU, how memory is divided, and who can use which files and devices.
2. **Abstraction provider:** hides hardware details behind simple ideas like *process*, *file* and *virtual memory*.

The **kernel** is the core part that always runs with full hardware privileges (*kernel mode*). Normal programs, including ours, run in *user mode* and must ask the kernel for services through **system calls** (e.g. `read`, `write`, `fork`).

**In our project:** our programs run in user mode. They read kernel information through `/proc` and never need root.

### Program vs process

- A **program** is a passive file on disk, e.g. `bin/scheduler`.
- A **process** is a program **in execution**. It has its own memory (code, data, heap, stack), a program counter, registers, open files and a process ID (PID).
- One program can be running as many processes at once (e.g. several terminal windows, each running `bash`).

The kernel keeps a **Process Control Block (PCB)** for every process: PID, state, CPU registers, scheduling information, memory information and open files. In Linux this is `struct task_struct`.

### Process states

`new → ready → running → waiting (blocked) → ready → … → terminated`

In `ps`, the `STAT` column shows the state:

| STAT | Meaning |
|------|---------|
| R | Running or ready to run (in the run queue) |
| S | Sleeping, waiting for an event (interruptible) |
| D | Waiting for I/O (uninterruptible) |
| T | Stopped (e.g. Ctrl+Z) |
| Z | Zombie: finished, but the parent hasn't collected its exit status yet |
| extra letters | `s` session leader, `l` multi-threaded, `+` foreground, `<` high priority, `N` low priority |

**In our project:** menu option 4 lists processes with PID, PPID (parent PID), user, STAT, %CPU, %MEM and command name.

---

## 2. The `/proc` file system

`/proc` is a **virtual file system**. Its files do not exist on any disk; the kernel generates their contents at the moment you read them. It is how the kernel shares its internal information with user programs as plain text.

| File | Contains |
|------|----------|
| `/proc/stat` | CPU time counters since boot, context switches, boot time, process counts |
| `/proc/meminfo` | Detailed memory figures |
| `/proc/<PID>/` | One directory per process: `status`, `cmdline`, `stat`, `maps`, … |
| `/proc/cpuinfo` | CPU model and features |
| `/proc/uptime` | Seconds since boot |

Tools like `ps`, `top` and `free` are themselves just programs that read `/proc`.

### CPU time counters (`/proc/stat`)

```text
cpu  user nice system idle iowait irq softirq steal guest guest_nice
```

Each value is the **total** time (in clock ticks, usually 1/100 s, called `USER_HZ`) that all CPUs spent in that state **since boot**:

| Field | Time spent … |
|-------|--------------|
| user | running normal user programs |
| nice | running user programs with lowered priority |
| system | running kernel code for programs (system calls) |
| idle | doing nothing |
| iowait | idle, but waiting for disk I/O to finish |
| irq / softirq | handling hardware / software interrupts |
| steal | (virtual machines) taken by the hypervisor for other VMs |
| guest, guest_nice | running a virtual CPU for a guest OS (already counted in user/nice) |

### Why one reading is not a CPU percentage

These counters only ever grow. A single reading gives the **average since boot**: on a machine that has been idle overnight it shows a low value even while the CPU is 100 % busy right now. Utilisation is about a **time interval**:

```text
CPU % = (Δtotal − Δidle) / Δtotal × 100     where Δ = reading2 − reading1
```

**In our project:** `get_cpu_usage` reads twice, 1 second apart (or over the logging interval), and applies this formula.

---

## 3. Memory: RAM, cache, and "available"

- **RAM (main memory)** is fast and *volatile*: its contents are lost when power goes off. Running processes and their data live here.
- Linux uses otherwise unused RAM as **page cache** (copies of recently used disk data) to speed up file access. This memory can be given back instantly when a program needs it.
- So `MemFree` (completely unused RAM) is usually small, and that is normal and good.
- `MemAvailable` = the kernel's estimate of memory available to start new programs without swapping, i.e. free memory + cache and buffers that can be dropped.
- **Swap** is disk space used as an overflow for RAM. It is much slower.

**In our project:** used = `MemTotal − MemAvailable`, and used % = used / total × 100.

### RAM usage vs disk usage

| | RAM | Disk |
|--|--|--|
| What | Working memory for running programs | Permanent storage for files |
| Lost at power off? | Yes | No |
| Speed | Nanoseconds | Microseconds (SSD) to milliseconds (HDD) |
| Size (typical) | 8–32 GB | 256 GB – several TB |
| Measured from | `/proc/meminfo` | `df` (file system statistics, via the `statfs` system call) |
| "Full" means | System starts swapping or killing processes (OOM killer) | You can't save new files |

---

## 4. Shell scripting and CSV

- **Bash** is a command interpreter and a programming language. A script is a text file of commands with variables, `if`, loops, functions and `case`.
- Linux tools follow the Unix philosophy: small tools that do one job and pass **text** between each other through **pipes** (`|`), e.g. `ps -e --no-headers | wc -l`.
- **Exit status:** every command returns 0 for success and non-zero for failure. `&&`, `||` and `if` use it. Our functions `return 1` when data is unavailable.
- `source file` runs a file **inside the current shell** (sharing its functions and variables); `bash file` runs it in a **new process**.
- **CSV (Comma-Separated Values)** is a plain-text table: one header line, then one line per record. Any spreadsheet program or Python/R can open it, and you can append to it with `>>`.

**In our project:** `monitor_lib.sh` is `source`d by `monitor.sh` and by the tests; `monitor.sh` is started with `bash` from the main menu; CSV rows are appended with `>>`.

---

## 5. CPU scheduling

### Why schedule?

**Multiprogramming** keeps several processes in memory so that when one waits for I/O, another can use the CPU. The **short-term (CPU) scheduler** picks which *ready* process runs next. The **dispatcher** then performs the context switch.

### Terms

| Term | Meaning |
|------|---------|
| Arrival time (AT) | When the process enters the ready queue |
| Burst time (BT) | CPU time the process needs |
| Completion time (CT) | When it finishes |
| Turnaround time (TAT) | `CT − AT`: total time from arrival to finish |
| Waiting time (WT) | `TAT − BT`: time spent in the ready queue, not running |
| Response time | First time on the CPU − AT (equal to WT for non-preemptive algorithms) |
| Throughput | Processes finished per unit of time |
| CPU utilisation | Percentage of time the CPU is busy (not idle) |

### Preemptive vs non-preemptive

- **Non-preemptive:** a running process keeps the CPU until it finishes or blocks. (Our FCFS and SJF.)
- **Preemptive:** the OS can take the CPU away, e.g. when a time slice ends (Round Robin) or a shorter job arrives (SRTF).

### FCFS (First Come, First Served)

- Run processes in order of arrival, like a queue at a bank.
- **+** simplest, fair in order, no starvation.
- **−** **convoy effect:** one long process at the front makes all the short ones behind it wait, giving a high average waiting time.

### SJF (Shortest Job First), non-preemptive

- Among the processes that have **arrived**, run the one with the smallest burst.
- **+** gives the **minimum average waiting time** of all non-preemptive algorithms (proof idea: moving a short job before a long one lowers the short job's wait by more than it raises the long job's wait).
- **−** needs to know burst times in advance; real OSes can only *predict* them (e.g. exponential averaging of past bursts).
- **−** **starvation:** long jobs may wait forever if short ones keep arriving. The fix is *aging* (slowly raising the priority of jobs that have waited long).

### Idle CPU

If no process has arrived yet, the CPU is idle. The Gantt chart must show this gap, and the next process starts at its arrival time, not earlier.

### Gantt chart

A timeline bar showing which process (or IDLE) used the CPU in each time interval. The numbers under the bar are the start/end times. From it you can read every CT directly.

```text
+--------+--------+--------+
| IDLE   | P1     | P2     |
+--------+--------+--------+
0        2        5        9
```

### What Linux really does

Linux uses a preemptive, fair-share scheduler (CFS, replaced by **EEVDF** in kernel 6.6), plus real-time policies (`SCHED_FIFO`, `SCHED_RR`). It does not know burst times. **Our simulator does not change or control it in any way.**

---

## 6. Memory management and paging

### Paging

- The process's **logical (virtual) address space** is divided into fixed-size **pages**; physical memory is divided into **frames** of the same size (commonly 4 KiB).
- A **page table** maps page number → frame number. The MMU (memory management unit hardware) translates every address using it, with a TLB as a cache.
- Benefits: no external fragmentation, processes are isolated from each other, and a process can be larger than physical memory.

### Demand paging and page faults

- With **demand paging**, a page is loaded only when it is first used.
- A **page hit:** the page is already in a frame.
- A **page fault:** the page is not in memory. The hardware traps to the kernel, which finds the page on disk (or swap), loads it into a frame, updates the page table, and restarts the instruction.
- If no frame is free, a **page replacement algorithm** chooses a **victim** page to remove (writing it back to disk first if it was modified, i.e. "dirty").
- Page faults are expensive (disk access is roughly 100,000× slower than RAM), so fewer faults means a faster system.
- **Hit ratio** = hits / references; **fault ratio** = faults / references.

### FIFO (First In, First Out)

Replace the page that has been in memory the longest.
- **+** simple (a queue).
- **−** ignores how often or how recently a page is used; a heavily used page that was loaded early gets thrown out.
- **−** suffers from **Belady's anomaly.**

### LRU (Least Recently Used)

Replace the page whose last use is furthest in the past. It uses the past to predict the future (locality of reference: pages used recently are likely to be used again soon).
- **+** usually much better than FIFO, and close to Optimal.
- **+** a *stack algorithm*, so it **never** suffers from Belady's anomaly.
- **−** exact LRU needs a timestamp or stack update on **every** memory access, which is too expensive in hardware. Real systems use approximations (reference bit, second-chance / clock algorithm). Linux uses active/inactive LRU lists.

### Optimal (OPT), for comparison only

Replace the page that will not be used for the longest time **in the future**. It gives the lowest possible number of faults but cannot be implemented in a real system, because the future is unknown. It is used as a benchmark. (Not implemented in this project.)

### Belady's anomaly

Normally more frames mean fewer faults. With FIFO, for some reference strings, **more frames give more faults**.

| `1 2 3 4 1 2 5 1 2 3 4 5` | 3 frames | 4 frames |
|--|--|--|
| FIFO faults | 9 | **10** |
| LRU faults | 10 | 8 |

LRU and OPT are *stack algorithms*: the pages kept with *n* frames are always a subset of those kept with *n+1* frames, so this cannot happen to them.

### Thrashing (related idea)

If processes have too few frames, they fault constantly and spend more time paging than computing. CPU utilisation drops sharply.

**In our project:** `bin/paging` simulates one process with a fixed number of frames, showing every hit, fault and victim for FIFO and LRU.

---

## 7. Real vs simulated: summary

| | Monitor | Scheduler | Paging |
|--|--|--|--|
| Source of data | Live kernel data | Your input | Your input |
| Same result every run? | No | Yes | Yes |
| Affects the real system? | No (read-only) | No | No |
| Shows | What Linux *is* doing | What FCFS/SJF *would* do | What FIFO/LRU *would* do |
