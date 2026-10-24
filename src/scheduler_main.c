#include <ctype.h>
#include <stdio.h>
#include <string.h>
#include "input.h"
#include "scheduling.h"

static int is_valid_id(const char *id)
{
    int i, len = strlen(id);

    if (len == 0 || len >= ID_SIZE)
        return 0;
    for (i = 0; i < len; i++) {
        if (!isalnum((unsigned char)id[i]))
            return 0;
    }
    return 1;
}

static int id_already_used(const Process p[], int count, const char *id)
{
    int i;

    for (i = 0; i < count; i++) {
        if (strcmp(p[i].id, id) == 0)
            return 1;
    }
    return 0;
}

/* Parses "ID ARRIVAL BURST". Returns 1 when all three parts are valid. */
static int parse_process(char *line, Process *proc)
{
    char *id = strtok(line, " \t,");
    char *arrival = strtok(NULL, " \t,");
    char *burst = strtok(NULL, " \t,");
    char *extra = strtok(NULL, " \t,");

    if (id == NULL || arrival == NULL || burst == NULL || extra != NULL)
        return 0;
    if (!is_valid_id(id))
        return 0;
    if (!parse_int(arrival, 0, MAX_TIME, &proc->arrival))
        return 0;
    if (!parse_int(burst, 1, MAX_TIME, &proc->burst))
        return 0;
    strcpy(proc->id, id);
    return 1;
}

static int read_one_process(Process p[], int index)
{
    char line[LINE_SIZE], prompt[64];

    snprintf(prompt, sizeof(prompt), "Process %d (ID ARRIVAL BURST): ", index + 1);
    while (read_line(prompt, line, LINE_SIZE)) {
        if (!parse_process(line, &p[index])) {
            printf("Invalid. Example: P1 0 5  (ID: 1-%d letters/digits, arrival 0-%d, burst 1-%d)\n",
                   ID_SIZE - 1, MAX_TIME, MAX_TIME);
        } else if (id_already_used(p, index, p[index].id)) {
            printf("Process ID '%s' is already used. Choose another ID.\n", p[index].id);
        } else {
            return 1;
        }
    }
    return 0;
}

static int read_processes(Process p[], int *n)
{
    int i;

    if (!read_int("Number of processes (1-20): ", 1, MAX_PROCESSES, n))
        return 0;
    for (i = 0; i < *n; i++) {
        if (!read_one_process(p, i))
            return 0;
    }
    return 1;
}

static void simulate(Process p[], int n, int algorithm)
{
    Gantt chart;

    run_schedule(p, n, algorithm, &chart);
    print_schedule(p, n, &chart, algorithm);
}

static void compare_both(Process p[], int n)
{
    double fcfs_tat, fcfs_wt, sjf_tat, sjf_wt;

    simulate(p, n, FCFS);
    compute_averages(p, n, &fcfs_tat, &fcfs_wt);
    simulate(p, n, SJF);
    compute_averages(p, n, &sjf_tat, &sjf_wt);
    printf("\n===== Comparison =====\n");
    printf("%-22s %16s %13s\n", "Algorithm", "Avg turnaround", "Avg waiting");
    printf("%-22s %16.2f %13.2f\n", algorithm_name(FCFS), fcfs_tat, fcfs_wt);
    printf("%-22s %16.2f %13.2f\n", algorithm_name(SJF), sjf_tat, sjf_wt);
}

static void show_menu(void)
{
    printf("\n------ CPU Scheduling Simulator ------\n");
    printf("(Simulation only: this does not change the real Linux scheduler.)\n");
    printf("1. FCFS (First Come, First Served)\n");
    printf("2. SJF (Shortest Job First, non-preemptive)\n");
    printf("3. Run both on the same processes and compare\n");
    printf("0. Back to main menu\n");
}

int main(void)
{
    Process p[MAX_PROCESSES];
    int n, choice;

    while (1) {
        show_menu();
        if (!read_int("Choose an option: ", 0, 3, &choice) || choice == 0)
            break;
        if (!read_processes(p, &n))
            break;
        if (choice == 3)
            compare_both(p, n);
        else
            simulate(p, n, choice);
    }
    return 0;
}
