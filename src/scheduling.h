#ifndef SCHEDULING_H
#define SCHEDULING_H

#define MAX_PROCESSES 20
#define MAX_SLOTS (2 * MAX_PROCESSES)
#define ID_SIZE 7
#define MAX_TIME 1000

#define FCFS 1
#define SJF 2

typedef struct {
    char id[ID_SIZE];
    int arrival;
    int burst;
    int completion;
    int turnaround;
    int waiting;
    int done;
} Process;

/* One block of the Gantt chart: a process (or IDLE) from start to end. */
typedef struct {
    char id[ID_SIZE];
    int start;
    int end;
} Slot;

typedef struct {
    Slot slots[MAX_SLOTS];
    int count;
} Gantt;

void run_schedule(Process p[], int n, int algorithm, Gantt *chart);
void compute_averages(const Process p[], int n, double *avg_turnaround, double *avg_waiting);
const char *algorithm_name(int algorithm);
void print_schedule(const Process p[], int n, const Gantt *chart, int algorithm);

#endif
