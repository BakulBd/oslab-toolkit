#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "input.h"

static void discard_rest_of_line(void)
{
    int c;

    do {
        c = getchar();
    } while (c != '\n' && c != EOF);
}

static void trim_end(char *buf)
{
    int len = strlen(buf);

    while (len > 0 && (buf[len - 1] == '\n' || buf[len - 1] == '\r' ||
                       buf[len - 1] == ' ' || buf[len - 1] == '\t')) {
        buf[len - 1] = '\0';
        len--;
    }
}

/* Returns 1 when a line was read, 0 at end of input. */
int read_line(const char *prompt, char *buf, int size)
{
    printf("%s", prompt);
    fflush(stdout);
    if (fgets(buf, size, stdin) == NULL) {
        printf("\n");
        return 0;
    }
    if (strchr(buf, '\n') == NULL && !feof(stdin)) {
        discard_rest_of_line();
        printf("Input line is too long.\n");
        buf[0] = '\0';
        return 1;
    }
    trim_end(buf);
    return 1;
}

/* Returns 1 when text is a whole number from min to max. */
int parse_int(const char *text, int min, int max, int *value)
{
    char *end;
    long num;

    errno = 0;
    num = strtol(text, &end, 10);
    if (end == text || *end != '\0' || errno == ERANGE)
        return 0;
    if (num < min || num > max)
        return 0;
    *value = (int)num;
    return 1;
}

/* Asks again until the number is valid. Returns 0 at end of input. */
int read_int(const char *prompt, int min, int max, int *value)
{
    char line[LINE_SIZE];

    while (read_line(prompt, line, LINE_SIZE)) {
        if (parse_int(line, min, max, value))
            return 1;
        printf("Invalid input. Enter a whole number from %d to %d.\n", min, max);
    }
    return 0;
}
