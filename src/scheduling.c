#include <stdio.h>
#include "scheduling.h"

static void reset_processes(Process p[], int n)
{
    int i;

    for (i = 0; i < n; i++) {
        p[i].completion = 0;
        p[i].turnaround = 0;
        p[i].waiting = 0;
        p[i].done = 0;
    }
}

/*
 * Returns 1 if process a should run before process b.
 * FCFS: earlier arrival first.
 * SJF:  shorter burst first; equal bursts use earlier arrival.
 * Complete ties keep b, which was entered earlier (lower index).
 */
static int runs_before(const Process *a, const Process *b, int algorithm)
{
    if (algorithm == SJF && a->burst != b->burst)
        return a->burst < b->burst;
    return a->arrival < b->arrival;
}

/* Index of the next process to run at this time, or -1 if none has arrived. */
static int pick_next(const Process p[], int n, int time, int algorithm)
{
    int i, best = -1;

    for (i = 0; i < n; i++) {
        if (p[i].done || p[i].arrival > time)
            continue;
        if (best == -1 || runs_before(&p[i], &p[best], algorithm))
            best = i;
    }
    return best;
}

static int earliest_waiting_arrival(const Process p[], int n)
{
    int i, earliest = -1;

    for (i = 0; i < n; i++) {
        if (!p[i].done && (earliest == -1 || p[i].arrival < earliest))
            earliest = p[i].arrival;
    }
    return earliest;
}

static void add_slot(Gantt *chart, const char *id, int start, int end)
{
    Slot *slot = &chart->slots[chart->count];

    snprintf(slot->id, ID_SIZE, "%s", id);
    slot->start = start;
    slot->end = end;
    chart->count++;
}

/* Non-preemptive scheduling: once a process starts, it runs to completion. */
void run_schedule(Process p[], int n, int algorithm, Gantt *chart)
{
    int time = 0, finished = 0, next, arrival;

    reset_processes(p, n);
    chart->count = 0;
    while (finished < n) {
        next = pick_next(p, n, time, algorithm);
        if (next == -1) {
            arrival = earliest_waiting_arrival(p, n);
            add_slot(chart, "IDLE", time, arrival);
            time = arrival;
            continue;
        }
        add_slot(chart, p[next].id, time, time + p[next].burst);
        time += p[next].burst;
        p[next].completion = time;
        p[next].turnaround = p[next].completion - p[next].arrival;
        p[next].waiting = p[next].turnaround - p[next].burst;
        p[next].done = 1;
        finished++;
    }
}

void compute_averages(const Process p[], int n, double *avg_turnaround, double *avg_waiting)
{
    int i, total_turnaround = 0, total_waiting = 0;

    for (i = 0; i < n; i++) {
        total_turnaround += p[i].turnaround;
        total_waiting += p[i].waiting;
    }
    *avg_turnaround = (double)total_turnaround / n;
    *avg_waiting = (double)total_waiting / n;
}

const char *algorithm_name(int algorithm)
{
    return algorithm == SJF ? "SJF (non-preemptive)" : "FCFS";
}

static void print_table(const Process p[], int n)
{
    int i;

    printf("%-8s %8s %6s %11s %11s %8s\n",
           "Process", "Arrival", "Burst", "Completion", "Turnaround", "Waiting");
    for (i = 0; i < n; i++) {
        printf("%-8s %8d %6d %11d %11d %8d\n", p[i].id, p[i].arrival, p[i].burst,
               p[i].completion, p[i].turnaround, p[i].waiting);
    }
}

static void print_gantt_border(const Gantt *chart)
{
    int i;

    printf("+");
    for (i = 0; i < chart->count; i++)
        printf("--------+");
    printf("\n");
}

static void print_gantt(const Gantt *chart)
{
    int i;

    printf("Gantt chart:\n");
    print_gantt_border(chart);
    printf("|");
    for (i = 0; i < chart->count; i++)
        printf(" %-6s |", chart->slots[i].id);
    printf("\n");
    print_gantt_border(chart);
    printf("%-9d", chart->slots[0].start);
    for (i = 0; i < chart->count; i++)
        printf("%-9d", chart->slots[i].end);
    printf("\n");
}

void print_schedule(const Process p[], int n, const Gantt *chart, int algorithm)
{
    double avg_turnaround, avg_waiting;

    compute_averages(p, n, &avg_turnaround, &avg_waiting);
    printf("\n===== %s =====\n", algorithm_name(algorithm));
    print_gantt(chart);
    printf("\n");
    print_table(p, n);
    printf("\nAverage turnaround time: %.2f\n", avg_turnaround);
    printf("Average waiting time:    %.2f\n", avg_waiting);
}
