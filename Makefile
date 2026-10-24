CC     = gcc
CFLAGS = -Wall -Wextra -std=c99 -pedantic -O2

SCHEDULER_SRC = src/scheduler_main.c src/scheduling.c src/input.c
PAGING_SRC    = src/paging_main.c src/paging.c src/input.c
TEST_SRC      = tests/test_algorithms.c src/scheduling.c src/paging.c src/input.c
HEADERS       = src/input.h src/scheduling.h src/paging.h

all: bin/scheduler bin/paging

bin/scheduler: $(SCHEDULER_SRC) $(HEADERS)
	@mkdir -p bin
	$(CC) $(CFLAGS) -o $@ $(SCHEDULER_SRC)

bin/paging: $(PAGING_SRC) $(HEADERS)
	@mkdir -p bin
	$(CC) $(CFLAGS) -o $@ $(PAGING_SRC)

bin/test_algorithms: $(TEST_SRC) $(HEADERS)
	@mkdir -p bin
	$(CC) $(CFLAGS) -o $@ $(TEST_SRC)

run: all
	bash oslab.sh

test: all bin/test_algorithms
	bash tests/run_tests.sh

clean:
	rm -rf bin

.PHONY: all run test clean
