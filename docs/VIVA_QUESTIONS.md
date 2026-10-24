# Viva Questions and Answers

Each question has a short **answer** you can say aloud, followed by the **reasoning**: why it is true, or how it connects to our code. Don't memorise the words. If you understand the reasoning, you can answer follow-up questions too.

---

## A. Operating system basics

**1. What is an operating system?**
**Answer:** Software that manages the hardware (CPU, memory, storage, devices) and provides services and abstractions to programs.
**Reasoning:** Without an OS, every program would have to control the hardware itself and could interfere with every other program. The OS shares resources fairly and safely (scheduling, memory protection, file permissions) and hides hardware details behind simple ideas like processes and files.

**2. What is the kernel? How is it different from the shell?**
**Answer:** The kernel is the core of the OS that runs in privileged mode and directly manages hardware. The shell (e.g. Bash) is an ordinary user program that reads your commands and asks the kernel to run them.
**Reasoning:** Our monitor script runs in the shell (user mode). It cannot touch hardware; it reads information the kernel publishes in `/proc`. That is why no root access is needed.

**3. What is the difference between a process and a program?**
**Answer:** A program is a passive file on disk; a process is a program in execution, with its own memory, registers, state and PID.
**Reasoning:** `bin/scheduler` is one program. If you open it in two terminals, there are two processes, each with its own PID and its own copy of the variables. Option 4 of our monitor lists processes, not programs.

**4. What is a PCB?**
**Answer:** The Process Control Block is the kernel's record for each process: PID, state, CPU registers, program counter, scheduling information, memory information and open files.
**Reasoning:** The kernel needs it to stop a process and resume it later (a context switch). Our `Process` struct is a tiny "simulated PCB" holding only the scheduling fields: id, arrival, burst and results.

**5. What process states exist? What do R, S and Z mean in `ps`?**
**Answer:** New, ready, running, waiting/blocked, terminated. In `ps`: R = running or ready, S = sleeping (waiting for an event), Z = zombie.
**Reasoning:** Most processes in our list are S because they are waiting for input or a timer. A zombie has finished, but its parent hasn't read its exit status yet; it uses almost no resources except its process table entry.

---

## B. Linux monitoring

**6. What is the purpose of `/proc`?**
**Answer:** `/proc` is a virtual file system through which the kernel exposes information about processes and the system as readable text files.
**Reasoning:** The files aren't stored on disk; the kernel creates their contents when you read them. This lets ordinary tools (`cat`, `grep`, our scripts) get system information without special system calls or root. `ps`, `top` and `free` all read `/proc` themselves.

**7. How do you calculate CPU usage? Why not use one reading?**
**Answer:** Read the `cpu` line of `/proc/stat` twice, an interval apart. CPU % = (Δtotal − Δidle) / Δtotal × 100, where idle includes iowait.
**Reasoning:** The numbers are cumulative ticks since boot. One reading gives the average since boot, which could be 2 % even if the CPU is 100 % busy right now. Only the *difference* over an interval shows recent usage. Our test uses known readings (1000→1200 total, 800→900 idle) and expects exactly 50.0 %.

**8. Why do you not add the guest columns?**
**Answer:** The kernel already includes guest time inside user and nice time, so adding them would count it twice.
**Reasoning:** We sum only fields 2–9 (user to steal). A test sets guest to 5000 and checks the result is unchanged.

**9. How is memory usage calculated? Why MemAvailable and not MemFree?**
**Answer:** Used = MemTotal − MemAvailable. MemAvailable includes cache that the kernel can free instantly; MemFree does not.
**Reasoning:** Linux fills idle RAM with disk cache because unused RAM is wasted. That makes MemFree look tiny even on a quiet system. MemAvailable is the kernel's own estimate of what new programs can actually get.

**10. What is the difference between RAM usage and disk usage?**
**Answer:** RAM usage is how much of the fast, temporary working memory running programs are using. Disk usage is how much of the permanent storage is filled with files.
**Reasoning:** RAM is cleared at power-off and is measured from `/proc/meminfo`. Disk keeps data and is measured with `df`. A full RAM makes the system slow (swapping) or makes the kernel kill processes; a full disk only stops you saving files. They are separate resources, so we show them separately.

**11. Why does `ps %CPU` differ from your CPU %?**
**Answer:** `ps` shows each process's CPU time divided by how long that process has existed (a lifetime average). Ours is the whole system's usage over the last interval.
**Reasoning:** A process that was busy for an hour and is now idle still shows a high `%CPU` in `ps`. Tools like `top` instead take two readings, just as we do for the whole system.

**12. How does the threshold alert work?**
**Answer:** After each measurement, CPU % and memory % are compared with the limits in `config/thresholds.conf`. If a value is *greater than* its limit, an ALERT line is printed and the CSV `alert` column shows `CPU`, `MEM` or `CPU+MEM`.
**Reasoning:** The comparison is done in `awk` because the values are decimals. `is_above` first checks the value really is a number, so `NA` (unavailable data) never causes a false alert.

**13. Why CSV for logging?**
**Answer:** CSV is plain text, easy to append one line at a time, and opens directly in spreadsheets or Python for graphs.
**Reasoning:** The project brief asks for no databases. A CSV row per measurement is the simplest durable format. The header is written only once, and missing data is stored as `NA` so a single failed reading doesn't stop a long log.

**14. Does your monitor need root? Is it safe?**
**Answer:** No root is needed. It only *reads* `/proc` and runs `ps` and `df`. It never runs anything the user types, and it parses the config file instead of executing it.
**Reasoning:** Menu input must match a number pattern and is only used in a `case` statement. A test writes `CPU_THRESHOLD=$(touch hacked)` into the config file and checks that the file `hacked` is never created.

---

## C. CPU scheduling

**15. What is CPU scheduling?**
**Answer:** Deciding which ready process gets the CPU next, and for how long.
**Reasoning:** With many processes and few CPU cores, the order matters a lot for waiting time and responsiveness. In our S1 test, FCFS gives an average wait of 17 while SJF gives 3, for the same jobs.

**16. Define arrival, burst, completion, turnaround and waiting time.**
**Answer:** Arrival is when a process becomes ready; burst is the CPU time it needs; completion is when it finishes; turnaround = completion − arrival; waiting = turnaround − burst.
**Reasoning:** Turnaround is the total time the process spent in the system. Of that, `burst` was spent running, so the rest must have been spent waiting. In the code these are exactly two subtractions after each process finishes.

**17. What is a Gantt chart?**
**Answer:** A timeline that shows which process used the CPU during each time interval, including idle gaps.
**Reasoning:** You can read every completion time directly from it. Our program stores it as a list of `Slot`s (id, start, end) and prints `| P1 | P2 |` with the times underneath.

**18. How does FCFS differ from SJF?**
**Answer:** FCFS runs processes in order of arrival. SJF, among the processes that have arrived, runs the one with the shortest burst.
**Reasoning:** In our code the *only* difference is the comparison in `runs_before()`: FCFS compares arrival times; SJF compares burst times first. FCFS is simple and starvation-free but suffers the convoy effect. SJF gives the minimum average waiting time but needs to know burst lengths, and it can starve long jobs.

**19. Why does SJF give the minimum average waiting time?**
**Answer:** Running a shorter job before a longer one lowers the short job's wait by more than it raises the long job's wait.
**Reasoning:** If jobs A (burst 2) and B (burst 8) are both waiting, A-then-B gives waits 0 + 2 = 2, while B-then-A gives 0 + 8 = 8. Swapping any long-before-short pair always helps, so the best order is shortest first.

**20. What is non-preemptive? Is your SJF preemptive?**
**Answer:** Non-preemptive means a running process keeps the CPU until it finishes. Our SJF is non-preemptive. The preemptive version is SRTF.
**Reasoning:** In S2, P3 (burst 1) arrives at time 4 while P1 runs until 7. P1 is not interrupted, so P3 starts at 7. Under SRTF, P3 would interrupt P1 at time 4.

**21. How do you handle processes arriving after time 0, and idle CPU?**
**Answer:** A process is considered only when `arrival ≤ current time`. If none qualifies, the CPU is IDLE until the next arrival, and an IDLE block goes into the Gantt chart.
**Reasoning:** Without this, a process could "start" before it exists, giving a negative waiting time. Test S3 has two idle gaps (0–2 and 5–10) and checks they appear.

**22. How are ties broken?**
**Answer:** FCFS: same arrival → entered first. SJF: same burst → earlier arrival → entered first.
**Reasoning:** `pick_next` scans from the first process to the last and only replaces its choice when it finds a *strictly* better one (`<`, not `<=`), so on a full tie the earlier-entered process stays. Tests S1, S2 and S3 each rely on a tie rule.

**23. What is the convoy effect? What is starvation?**
**Answer:** Convoy effect: in FCFS, short processes wait behind one long process. Starvation: in SJF, a long process may never run if short ones keep arriving.
**Reasoning:** S1 shows the convoy effect (P1 = 24 at the front: average wait 17). The fix for starvation is *aging*: increasing the priority of processes the longer they wait.

**24. Does your simulator control the Linux scheduler?**
**Answer:** No. It only calculates what FCFS or SJF *would* do for the numbers entered.
**Reasoning:** Changing real scheduling needs system calls like `sched_setscheduler` and often root. Linux uses its own preemptive fair scheduler (EEVDF since kernel 6.6, CFS before that), which doesn't know burst times in advance.

---

## D. Memory and page replacement

**25. What are pages and frames?**
**Answer:** A page is a fixed-size block of a process's virtual (logical) memory; a frame is a block of the same size in physical RAM.
**Reasoning:** The page table maps pages to frames, so a process doesn't need to be in one continuous piece of RAM, and not all of its pages need to be in RAM at once. In our simulator, "frames" is the number of physical slots available.

**26. What is a page fault?**
**Answer:** A page fault happens when a process accesses a page that is not currently in physical memory. The OS must load it from disk, replacing another page if no frame is free.
**Reasoning:** Disk is about 100,000 times slower than RAM, so faults are expensive and the goal of a replacement algorithm is to minimise them. In our table, `FAULT` means the page wasn't in any frame.

**27. What is a page hit? What are the hit ratio and fault ratio?**
**Answer:** A hit means the page is already in a frame. Hit ratio = hits / total references; fault ratio = faults / total references.
**Reasoning:** Every reference is either a hit or a fault, so hits + faults = total. Our tests check this on every run as a sanity check.

**28. How do FIFO and LRU differ?**
**Answer:** FIFO replaces the page that was *loaded* earliest. LRU replaces the page that was *used* least recently.
**Reasoning:** In our code both use a timestamp per frame and replace the smallest. FIFO sets it only when a page is loaded; LRU also refreshes it on every hit. In test P6 (`1 2 3 1 4`, 3 frames), page 1 was used again at step 4, so LRU keeps it and removes 2, while FIFO still removes 1.

**29. Why is LRU usually better than FIFO?**
**Answer:** Because of locality of reference: pages used recently are likely to be used again soon. LRU keeps them; FIFO may throw out a heavily used page just because it was loaded early.
**Reasoning:** On the textbook string, FIFO has 15 faults and LRU 12 (test P1).

**30. What is Belady's anomaly?**
**Answer:** With FIFO, some reference strings cause *more* page faults when you give the process *more* frames.
**Reasoning:** Test P2: `1 2 3 4 1 2 5 1 2 3 4 5` gives FIFO 9 faults with 3 frames and 10 with 4. LRU is a *stack algorithm*: the pages it keeps with n frames are always a subset of those with n+1 frames, so it can never get worse (10 → 8).

**31. What is the Optimal algorithm, and why isn't it in the project?**
**Answer:** Optimal replaces the page that won't be used for the longest time in the future. It gives the fewest faults, but needs to know the future, so a real OS cannot use it.
**Reasoning:** It is used only as a benchmark to compare others against. It was not in our brief, and we kept the scope to FIFO and LRU.

**32. Is exact LRU used in real operating systems?**
**Answer:** Not exactly. Recording a timestamp on every memory access is too expensive, so real systems approximate it with reference bits (e.g. the clock / second-chance algorithm).
**Reasoning:** Our simulator only processes up to 50 references, so a timestamp per frame is cheap and easy to explain. Linux uses active and inactive lists to approximate LRU.

---

## E. Our implementation

**33. Why did you use both C and Bash?**
**Answer:** Bash for system monitoring, because Linux exposes that information as text files and commands. C for the algorithms, because they need structs, arrays and exact integer logic.
**Reasoning:** Reading `/proc/meminfo` in Bash takes one `awk` line; in C it would need file parsing code. Scheduling with structs and loops is natural in C, but in Bash it would be awkward and slow. Each language is used where it fits best, matching the course's tools.

**34. How did you avoid duplicating code?**
**Answer:** FCFS and SJF share one `run_schedule()` loop; FIFO and LRU share one `run_paging()` loop. Input checking is in one `input.c` used by both C programs, and one `read_number` is used by both Bash menus. CSV logging and the alert watch share `monitor_loop`.
**Reasoning:** If the loop were copied, a bug fix in one copy could be forgotten in the other. Sharing also makes the difference between algorithms obvious: one line each.

**35. How did you handle invalid input?**
**Answer:** Every input is read as a full line and checked: format (digits only), range, number of values, ID characters and duplicates. Invalid input shows a message and asks again; end of input exits cleanly.
**Reasoning:** We use `fgets` + `strtol` instead of `scanf`, because `scanf` leaves bad characters in the buffer (causing infinite loops) and accepts `12abc` as 12. `test_cli.sh` sends more than 20 kinds of bad input.

**36. How did you test the correctness of your algorithms?**
**Answer:** We calculated the expected results by hand, put them into C unit tests that call the algorithm functions directly, and compared every value: CT, TAT and WT per process, Gantt blocks, averages, hits, faults and individual steps. We also ran the real programs on input files and bad input.
**Reasoning:** The program never contains the answers; they are only in the tests. The cases cover arrivals at 0 and later, equal bursts, idle gaps, unsorted input, repeated pages, 1 frame, more frames than pages, and Belady's anomaly. We also checked that deliberately broken code makes the tests fail.

**37. How did you test the monitor when the values keep changing?**
**Answer:** The file paths can be replaced, so the tests use fake `/proc/stat` and `/proc/meminfo` files with numbers we chose and worked out by hand. Missing files and missing commands are also tested. For the real system, we only check that the values are sensible (CPU between 0 and 100, MemTotal matches `free`).
**Reasoning:** You cannot predict live CPU usage, but you can predict the formula's result for known inputs.

**38. What does the Makefile do?**
**Answer:** It records how to build each program from its source files. `make` builds, `make test` builds and runs all tests, `make clean` removes the compiled programs.
**Reasoning:** Make compares file times and rebuilds only what changed. It also makes sure everyone compiles with the same flags (`-Wall -Wextra -std=c99 -pedantic`).

**39. What are the limitations of this project?**
**Answer:** Only FCFS and non-preemptive SJF (no Round Robin, priority or SRTF), and no context-switch cost or I/O bursts. Only FIFO and LRU, for one process with a fixed number of frames. Fixed input limits (20 processes, 50 references, 10 frames). CPU % is an average over the interval. It is Linux-only.
**Reasoning:** The brief asked for a simple project aligned with the syllabus. Each limitation is a possible extension: Round Robin needs a time quantum and a ready queue; Optimal needs to look ahead in the reference string.

**40. If you had more time, what would you add?**
**Answer:** Round Robin and preemptive SJF (SRTF), the Optimal page replacement algorithm for comparison, and reading the CSV log to show minimum, maximum and average values.
**Reasoning:** Optimal fits the existing structure: only the victim choice in `choose_frame` changes (look ahead instead of using stamps). Round Robin and SRTF are preemptive, so the loop would have to run one time unit (or one quantum) at a time instead of a whole burst. That is a bigger change, which is why we finished and verified the required features first.
