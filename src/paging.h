#ifndef PAGING_H
#define PAGING_H

#define MAX_FRAMES 10
#define MAX_REFS 50
#define MAX_PAGE 99
#define EMPTY -1

#define FIFO 1
#define LRU 2

/* What happened at one position of the reference string. */
typedef struct {
    int page;
    int hit;
    int replaced;
    int frames[MAX_FRAMES];
} Step;

typedef struct {
    Step steps[MAX_REFS];
    int step_count;
    int frame_count;
    int hits;
    int faults;
} PagingResult;

void run_paging(const int refs[], int n, int frame_count, int algorithm, PagingResult *result);
const char *paging_name(int algorithm);
void print_paging(const PagingResult *result, int algorithm);

#endif
