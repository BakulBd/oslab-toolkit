#include <stdio.h>
#include <string.h>
#include "paging.h"

static int find_page(const int frames[], int frame_count, int page)
{
    int i;

    for (i = 0; i < frame_count; i++) {
        if (frames[i] == page)
            return i;
    }
    return -1;
}

/* Uses an empty frame if there is one, otherwise the frame with the oldest stamp. */
static int choose_frame(const int frames[], const int stamp[], int frame_count)
{
    int i, victim = 0;

    for (i = 0; i < frame_count; i++) {
        if (frames[i] == EMPTY)
            return i;
        if (stamp[i] < stamp[victim])
            victim = i;
    }
    return victim;
}

/*
 * stamp[i] is the time (step number) linked to the page in frame i.
 * FIFO: the stamp is set only when the page is loaded  -> oldest loaded page leaves.
 * LRU:  the stamp is also updated on every hit         -> least recently used page leaves.
 */
void run_paging(const int refs[], int n, int frame_count, int algorithm, PagingResult *result)
{
    int frames[MAX_FRAMES], stamp[MAX_FRAMES];
    int t, slot;
    Step *step;

    for (slot = 0; slot < frame_count; slot++) {
        frames[slot] = EMPTY;
        stamp[slot] = 0;
    }
    result->step_count = n;
    result->frame_count = frame_count;
    result->hits = 0;
    result->faults = 0;

    for (t = 0; t < n; t++) {
        step = &result->steps[t];
        step->page = refs[t];
        step->replaced = EMPTY;
        slot = find_page(frames, frame_count, refs[t]);
        if (slot != -1) {
            step->hit = 1;
            result->hits++;
            if (algorithm == LRU)
                stamp[slot] = t;
        } else {
            step->hit = 0;
            result->faults++;
            slot = choose_frame(frames, stamp, frame_count);
            step->replaced = frames[slot];
            frames[slot] = refs[t];
            stamp[slot] = t;
        }
        memcpy(step->frames, frames, sizeof(int) * frame_count);
    }
}

const char *paging_name(int algorithm)
{
    return algorithm == LRU ? "LRU (Least Recently Used)" : "FIFO (First In, First Out)";
}

static void print_header(int frame_count)
{
    int i;

    printf("%-5s %-5s |", "Step", "Page");
    for (i = 0; i < frame_count; i++)
        printf(" F%-2d", i + 1);
    printf(" | %-6s %s\n", "Result", "Replaced");
}

static void print_step(const Step *step, int number, int frame_count)
{
    int i;

    printf("%-5d %-5d |", number, step->page);
    for (i = 0; i < frame_count; i++) {
        if (step->frames[i] == EMPTY)
            printf(" %-3s", "-");
        else
            printf(" %-3d", step->frames[i]);
    }
    printf(" | %-6s", step->hit ? "HIT" : "FAULT");
    if (step->replaced != EMPTY)
        printf(" %d", step->replaced);
    printf("\n");
}

void print_paging(const PagingResult *result, int algorithm)
{
    int t;

    printf("\n===== %s, %d frames =====\n", paging_name(algorithm), result->frame_count);
    print_header(result->frame_count);
    for (t = 0; t < result->step_count; t++)
        print_step(&result->steps[t], t + 1, result->frame_count);
    printf("\nTotal references: %d\n", result->step_count);
    printf("Page hits:        %d\n", result->hits);
    printf("Page faults:      %d\n", result->faults);
    printf("Hit ratio:        %.2f%%\n", 100.0 * result->hits / result->step_count);
    printf("Fault ratio:      %.2f%%\n", 100.0 * result->faults / result->step_count);
}
