#include <stdlib.h>
#include <unistd.h>
#include <stdio.h>
#include <pthread.h>

#define N 10

int counter = 0; 
pthread_mutex_t mtx = PTHREAD_MUTEX_INITIALIZER;

void* worker(void* arg){
	(void)arg;
	for (int i = 0; i < 100000; i++){
		pthread_mutex_lock(&mtx);
		counter++;
		pthread_mutex_unlock(&mtx);
	}
	return NULL;
}

int main(void){
	pthread_t threads[N];

	for (int i = 0; i < N; i++){
		pthread_create(&threads[i], NULL, worker, NULL);
	}
	for (int i = 0; i < N; i++){
		pthread_join(threads[i], NULL);
	}

	printf("expected: %d\n", N * 100000);
	printf("actual:   %d\n", counter);

	pthread_mutex_destroy(&mtx);
	return 0;
}
