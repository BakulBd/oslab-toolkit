# Installation and Usage

## 1. Requirements

| Tool | Why | Check with |
|------|-----|-----------|
| Linux (Ubuntu, Debian, Fedora, WSL …) | Needs `/proc` | `ls /proc/stat` |
| GCC | Compiles the C programs | `gcc --version` |
| GNU Make | Runs the build | `make --version` |
| Bash 4 or newer | Runs the scripts | `bash --version` |
| procps (`ps`, `free`) and coreutils (`df`) | Monitor commands | `ps --version`, `df --version` |

Most Linux systems already have these. If GCC or Make is missing on Ubuntu/Debian, an administrator can install them with:

```bash
sudo apt install build-essential
```

That is the only step that needs `sudo`. The project itself never uses root.

## 2. Get the code

```bash
git clone <your-repository-url> oslab-toolkit   # or copy the folder
cd oslab-toolkit
```

## 3. Build

```bash
make
```

Expected output:

```text
gcc -Wall -Wextra -std=c99 -pedantic -O2 -o bin/scheduler src/scheduler_main.c src/scheduling.c src/input.c
gcc -Wall -Wextra -std=c99 -pedantic -O2 -o bin/paging src/paging_main.c src/paging.c src/input.c
```

There should be **no warnings**. The compiled programs go in `bin/`.

What the flags mean:

| Flag | Meaning |
|------|---------|
| `-Wall -Wextra` | Turn on most warnings, so mistakes show up early |
| `-std=c99` | Use the C99 standard |
| `-pedantic` | Warn about anything outside that standard |
| `-O2` | Normal optimisation |
| `-o bin/scheduler` | Name of the output program |

Building without make (same result):

```bash
mkdir -p bin
gcc -Wall -Wextra -std=c99 -o bin/scheduler src/scheduler_main.c src/scheduling.c src/input.c
gcc -Wall -Wextra -std=c99 -o bin/paging    src/paging_main.c    src/paging.c    src/input.c
```

## 4. Run

```bash
bash oslab.sh        # or: make run   or: ./oslab.sh
```

Each module can also be started directly:

```bash
bash scripts/monitor.sh
./bin/scheduler
./bin/paging
```

### Using the sample inputs (good for a demo)

The simulators read from the keyboard, so a file can be fed in with `<`:

```bash
./bin/scheduler < tests/inputs/sched_textbook.txt
./bin/scheduler < tests/inputs/sched_idle.txt
./bin/paging    < tests/inputs/paging_textbook.txt
./bin/paging    < tests/inputs/paging_belady.txt
```

### Input formats

- **Scheduler, one line per process:** `ID ARRIVAL BURST`, for example `P1 0 5`
  - ID: 1–6 letters or digits, must be unique
  - Arrival: 0–1000, Burst: 1–1000
- **Paging reference string:** numbers 0–99 separated by spaces or commas, e.g. `7 0 1 2 0 3` or `7,0,1,2`. At most 50 numbers.
- **Frames:** 1–10
- **Ctrl+D** (end of input) leaves any program cleanly.

### Where the monitor saves files

| File | Content |
|------|---------|
| `logs/system_log.csv` | CSV measurements (created when you use option 5) |
| `config/thresholds.conf` | Alert limits (updated when you use option 6) |

You can choose a different CSV file:

```bash
LOG_FILE=/tmp/my_log.csv bash scripts/monitor.sh
```

## 5. Run the tests

```bash
make test
```

The last line should be `ALL TEST SUITES PASSED`. See [TEST_CASES.md](TEST_CASES.md) for what is tested.

## 6. Clean

```bash
make clean     # deletes bin/
```

## 7. Troubleshooting

| Problem | Cause and fix |
|---------|---------------|
| `Permission denied` running `./oslab.sh` | The execute bit was lost (e.g. copied from Windows). Run `chmod +x oslab.sh scripts/*.sh tests/*.sh` or just use `bash oslab.sh`. |
| `'scheduler' is not built yet` | Run `make` first. |
| `gcc: command not found` | Install GCC (see section 1). |
| `$'\r': command not found` | The scripts were saved with Windows line endings. Run `sed -i 's/\r$//' oslab.sh scripts/*.sh tests/*.sh`. |
| CPU or memory shows "unavailable" | `/proc` is not mounted or not readable (rare; some containers). The program reports this instead of printing wrong numbers. |
| Disk usage shows a different list from `df -h` | We hide virtual file systems (tmpfs, devtmpfs, squashfs, efivarfs, overlay) so only real disks show. |
