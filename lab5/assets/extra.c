#include <stdio.h>
#include <unistd.h>
#include <sys/types.h>

int main(){
	pid_t pid = getpid();

	printf("[%d] start\n", pid);

	for (int i=0; i<6; i++){
		printf("[%d] working\n", pid);
		sleep(10);
	}

	printf("[%d] done\n", pid);
	return 0;
}
