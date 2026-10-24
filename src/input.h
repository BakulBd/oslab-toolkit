#ifndef INPUT_H
#define INPUT_H

#define LINE_SIZE 256

int read_line(const char *prompt, char *buf, int size);
int parse_int(const char *text, int min, int max, int *value);
int read_int(const char *prompt, int min, int max, int *value);

#endif
