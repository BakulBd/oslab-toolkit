/*
 * Unit tests for the scheduling and paging algorithms.
 * Every expected value below was calculated by hand (see docs/TEST_CASES.md).
 */
#include <stdio.h>
#include <string.h>
#include "../src/input.h"
#include "../src/scheduling.h"

static int passed = 0;
static int failed = 0;

static void check_int(const char *name, int actual, int expected)
{
    if (actual == expected) {
        passed++;
        return;
    }
    failed++;
    printf("FAIL: %s: expected %d, got %d\n", name, expected, actual);
}

static void check_text(const char *name, const char *actual, const char *expected)
{
    if (strcmp(actual, expected) == 0) {
        passed++;
        return;
    }
    failed++;
    printf("FAIL: %s:\n  expected: %s\n  got:      %s\n", name, expected, actual);
}

static void check_double(const char *name, double actual, double expected)
{
    double diff = actual - expected;

    if (diff < 0)
        diff = -diff;
    if (diff < 0.0001) {
        passed++;
        return;
    }
    failed++;
    printf("FAIL: %s: expected %.2f, got %.2f\n", name, expected, actual);
}

/* ---------------- Scheduling helpers ---------------- */

static void set_process(Process *p, const char *id, int arrival, int burst)
{
    snprintf(p->id, ID_SIZE, "%s", id);
    p->arrival = arrival;
    p->burst = burst;
}

/* Turns the Gantt chart into text like "IDLE:0-2 P1:2-5". */
static void gantt_to_text(const Gantt *chart, char *buf, int size)
{
    int i, used = 0;

    buf[0] = '\0';
    for (i = 0; i < chart->count && used < size; i++) {
        used += snprintf(buf + used, size - used, "%s%s:%d-%d", i > 0 ? " " : "",
                         chart->slots[i].id, chart->slots[i].start, chart->slots[i].end);
    }
}

static void check_schedule(const char *name, Process p[], int n, int algorithm,
                           const char *gantt, const int ct[], const int tat[],
                           const int wt[], double avg_tat, double avg_wt)
{
    Gantt chart;
    char text[512], label[128];
    double got_tat, got_wt;
    int i;

    run_schedule(p, n, algorithm, &chart);
    gantt_to_text(&chart, text, sizeof(text));
    snprintf(label, sizeof(label), "%s %s gantt", name, algorithm_name(algorithm));
    check_text(label, text, gantt);
    for (i = 0; i < n; i++) {
        snprintf(label, sizeof(label), "%s %s %s completion", name, algorithm_name(algorithm), p[i].id);
        check_int(label, p[i].completion, ct[i]);
        snprintf(label, sizeof(label), "%s %s %s turnaround", name, algorithm_name(algorithm), p[i].id);
        check_int(label, p[i].turnaround, tat[i]);
        snprintf(label, sizeof(label), "%s %s %s waiting", name, algorithm_name(algorithm), p[i].id);
        check_int(label, p[i].waiting, wt[i]);
    }
    compute_averages(p, n, &got_tat, &got_wt);
    snprintf(label, sizeof(label), "%s %s average turnaround", name, algorithm_name(algorithm));
    check_double(label, got_tat, avg_tat);
    snprintf(label, sizeof(label), "%s %s average waiting", name, algorithm_name(algorithm));
    check_double(label, got_wt, avg_wt);
}

/* ---------------- Scheduling tests ---------------- */

static void test_all_arrive_at_zero(void)
{
    Process p[3];
    int fcfs_ct[] = {24, 27, 30}, fcfs_tat[] = {24, 27, 30}, fcfs_wt[] = {0, 24, 27};
    int sjf_ct[] = {30, 3, 6}, sjf_tat[] = {30, 3, 6}, sjf_wt[] = {6, 0, 3};

    set_process(&p[0], "P1", 0, 24);
    set_process(&p[1], "P2", 0, 3);
    set_process(&p[2], "P3", 0, 3);
    check_schedule("S1", p, 3, FCFS, "P1:0-24 P2:24-27 P3:27-30",
                   fcfs_ct, fcfs_tat, fcfs_wt, 27.0, 17.0);
    check_schedule("S1", p, 3, SJF, "P2:0-3 P3:3-6 P1:6-30",
                   sjf_ct, sjf_tat, sjf_wt, 13.0, 3.0);
}

static void test_different_arrivals(void)
{
    Process p[4];
    int fcfs_ct[] = {7, 11, 12, 16}, fcfs_tat[] = {7, 9, 8, 11}, fcfs_wt[] = {0, 5, 7, 7};
    int sjf_ct[] = {7, 12, 8, 16}, sjf_tat[] = {7, 10, 4, 11}, sjf_wt[] = {0, 6, 3, 7};

    set_process(&p[0], "P1", 0, 7);
    set_process(&p[1], "P2", 2, 4);
    set_process(&p[2], "P3", 4, 1);
    set_process(&p[3], "P4", 5, 4);
    check_schedule("S2", p, 4, FCFS, "P1:0-7 P2:7-11 P3:11-12 P4:12-16",
                   fcfs_ct, fcfs_tat, fcfs_wt, 8.75, 4.75);
    check_schedule("S2", p, 4, SJF, "P1:0-7 P3:7-8 P2:8-12 P4:12-16",
                   sjf_ct, sjf_tat, sjf_wt, 8.0, 4.0);
    /* Running again on the same array must give the same result. */
    check_schedule("S2 rerun", p, 4, FCFS, "P1:0-7 P2:7-11 P3:11-12 P4:12-16",
                   fcfs_ct, fcfs_tat, fcfs_wt, 8.75, 4.75);
}

static void test_idle_cpu(void)
{
    Process p[4];
    int fcfs_ct[] = {5, 12, 16, 17}, fcfs_tat[] = {3, 2, 5, 6}, fcfs_wt[] = {0, 0, 1, 5};
    int sjf_ct[] = {5, 12, 17, 13}, sjf_tat[] = {3, 2, 6, 2}, sjf_wt[] = {0, 0, 2, 1};

    set_process(&p[0], "P1", 2, 3);
    set_process(&p[1], "P2", 10, 2);
    set_process(&p[2], "P3", 11, 4);
    set_process(&p[3], "P4", 11, 1);
    check_schedule("S3", p, 4, FCFS, "IDLE:0-2 P1:2-5 IDLE:5-10 P2:10-12 P3:12-16 P4:16-17",
                   fcfs_ct, fcfs_tat, fcfs_wt, 4.0, 1.5);
    check_schedule("S3", p, 4, SJF, "IDLE:0-2 P1:2-5 IDLE:5-10 P2:10-12 P4:12-13 P3:13-17",
                   sjf_ct, sjf_tat, sjf_wt, 3.25, 0.75);
}

static void test_identical_bursts_unsorted_input(void)
{
    Process p[3];
    int ct[] = {9, 3, 6}, tat[] = {7, 3, 5}, wt[] = {4, 0, 2};

    set_process(&p[0], "P3", 2, 3);
    set_process(&p[1], "P1", 0, 3);
    set_process(&p[2], "P2", 1, 3);
    check_schedule("S4", p, 3, FCFS, "P1:0-3 P2:3-6 P3:6-9", ct, tat, wt, 5.0, 2.0);
    check_schedule("S4", p, 3, SJF, "P1:0-3 P2:3-6 P3:6-9", ct, tat, wt, 5.0, 2.0);
}

static void test_single_late_process(void)
{
    Process p[1];
    int ct[] = {8}, tat[] = {3}, wt[] = {0};

    set_process(&p[0], "P1", 5, 3);
    check_schedule("S5", p, 1, FCFS, "IDLE:0-5 P1:5-8", ct, tat, wt, 3.0, 0.0);
    check_schedule("S5", p, 1, SJF, "IDLE:0-5 P1:5-8", ct, tat, wt, 3.0, 0.0);
}

/* ---------------- Input parsing tests ---------------- */

static void test_parse_int(void)
{
    int value = -999;

    check_int("parse '12'", parse_int("12", 0, 100, &value), 1);
    check_int("parse '12' value", value, 12);
    check_int("parse '' rejected", parse_int("", 0, 100, &value), 0);
    check_int("parse 'abc' rejected", parse_int("abc", 0, 100, &value), 0);
    check_int("parse '12a' rejected", parse_int("12a", 0, 100, &value), 0);
    check_int("parse '3.5' rejected", parse_int("3.5", 0, 100, &value), 0);
    check_int("parse '-1' below min rejected", parse_int("-1", 0, 100, &value), 0);
    check_int("parse '101' above max rejected", parse_int("101", 0, 100, &value), 0);
    check_int("parse huge number rejected", parse_int("99999999999999999999", 0, 100, &value), 0);
}

int main(void)
{
    test_all_arrive_at_zero();
    test_different_arrivals();
    test_idle_cpu();
    test_identical_bursts_unsorted_input();
    test_single_late_process();
    test_parse_int();
    printf("Algorithm unit tests: %d passed, %d failed\n", passed, failed);
    return failed == 0 ? 0 : 1;
}
