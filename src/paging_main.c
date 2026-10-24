#include <stdio.h>
#include <string.h>
#include "input.h"
#include "paging.h"

/* Splits "7 0 1 2" or "7,0,1,2" into refs. Returns the count, or 0 if invalid. */
static int parse_references(char *line, int refs[])
{
    char *token = strtok(line, " \t,");
    int count = 0;

    while (token != NULL) {
        if (count == MAX_REFS) {
            printf("Too many pages. The maximum is %d.\n", MAX_REFS);
            return 0;
        }
        if (!parse_int(token, 0, MAX_PAGE, &refs[count])) {
            printf("'%s' is not a page number from 0 to %d.\n", token, MAX_PAGE);
            return 0;
        }
        count++;
        token = strtok(NULL, " \t,");
    }
    if (count == 0)
        printf("The reference string is empty.\n");
    return count;
}

static int read_references(int refs[], int *n)
{
    char line[LINE_SIZE];

    while (read_line("Page reference string (e.g. 7 0 1 2 0 3): ", line, LINE_SIZE)) {
        *n = parse_references(line, refs);
        if (*n > 0)
            return 1;
    }
    return 0;
}

static void simulate(const int refs[], int n, int frames, int algorithm, PagingResult *result)
{
    run_paging(refs, n, frames, algorithm, result);
    print_paging(result, algorithm);
}

static void compare_both(const int refs[], int n, int frames)
{
    PagingResult fifo, lru;

    simulate(refs, n, frames, FIFO, &fifo);
    simulate(refs, n, frames, LRU, &lru);
    printf("\n===== Comparison (%d frames) =====\n", frames);
    printf("%-28s %6s %8s\n", "Algorithm", "Hits", "Faults");
    printf("%-28s %6d %8d\n", paging_name(FIFO), fifo.hits, fifo.faults);
    printf("%-28s %6d %8d\n", paging_name(LRU), lru.hits, lru.faults);
}

static void show_menu(void)
{
    printf("\n------ Page Replacement Simulator ------\n");
    printf("(Simulation only: this does not change real Linux memory management.)\n");
    printf("1. FIFO (First In, First Out)\n");
    printf("2. LRU (Least Recently Used)\n");
    printf("3. Run both on the same input and compare\n");
    printf("0. Back to main menu\n");
}

int main(void)
{
    int refs[MAX_REFS];
    int n, frames, choice;
    PagingResult result;

    while (1) {
        show_menu();
        if (!read_int("Choose an option: ", 0, 3, &choice) || choice == 0)
            break;
        if (!read_references(refs, &n))
            break;
        if (!read_int("Number of frames (1-10): ", 1, MAX_FRAMES, &frames))
            break;
        if (choice == 3)
            compare_both(refs, n, frames);
        else
            simulate(refs, n, frames, choice, &result);
    }
    return 0;
}
