/* Gives the simulated board a serial port: a pseudo-terminal that any terminal
 * program or scripts/board.py can open like a USB serial adapter. */
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <termios.h>
#include <time.h>
#include <unistd.h>

static int port = -1;

extern "C" {

/* Creates the port and prints its name. Returns 0 on success. */
int serial_open(void)
{
    struct termios mode;

    port = posix_openpt(O_RDWR | O_NOCTTY);
    if (port < 0 || grantpt(port) != 0 || unlockpt(port) != 0) {
        perror("pseudo-terminal");
        return -1;
    }
    /* Holding the other end open keeps the port alive between two programs. */
    int terminal = open(ptsname(port), O_RDWR | O_NOCTTY);
    if (terminal < 0 || tcgetattr(terminal, &mode) != 0) {
        perror(ptsname(port));
        return -1;
    }
    mode.c_iflag = 0;
    mode.c_oflag = 0;
    mode.c_lflag = 0;
    tcsetattr(terminal, TCSANOW, &mode);
    fcntl(port, F_SETFL, O_NONBLOCK);
    printf("Serial port: %s\n", ptsname(port));
    fflush(stdout);
    return 0;
}

/* Returns the next byte from the terminal, or -1 if there is none. */
int serial_read(void)
{
    unsigned char byte;
    return read(port, &byte, 1) == 1 ? byte : -1;
}

void serial_write(int value)
{
    unsigned char byte = (unsigned char)value;
    while (write(port, &byte, 1) < 0 && errno == EAGAIN) {
        usleep(1000);
    }
}

/* Waits until this much real time has passed since the first call, so that a fast
 * simulation does not run ahead of the program at the other end. */
void serial_pace(int milliseconds)
{
    static struct timespec start;
    struct timespec now;

    clock_gettime(CLOCK_MONOTONIC, &now);
    if (start.tv_sec == 0) {
        start = now;
    }
    long long elapsed = (now.tv_sec - start.tv_sec) * 1000LL
                      + (now.tv_nsec - start.tv_nsec) / 1000000LL;
    if (milliseconds > elapsed) {
        usleep((useconds_t)((milliseconds - elapsed) * 1000LL));
    }
}

}  // extern "C"
