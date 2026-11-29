#include <stdlib.h>
#include <unistd.h>
#include <stdio.h>
#include <signal.h>

volatile sig_atomic_t stop = 0;

void sig_handler(int signum){
	(void)signum;
    const char msg[] = "program terminated\n";
    write(STDOUT_FILENO, msg, sizeof(msg) - 1);
    stop = 1;
}

int main(void){
	struct sigaction sa;
    sa.sa_handler = sig_handler;
    sigemptyset(&sa.sa_mask);
    sa.sa_flags = 0;

    if (sigaction(SIGINT, &sa, NULL) == -1){
        perror("sigaction");
        return 1;
    }

    printf("press ctrl+c to terminate\n");

    while (!stop){
        sleep(1);
    }

    printf("done\n");
	return 0;
}
