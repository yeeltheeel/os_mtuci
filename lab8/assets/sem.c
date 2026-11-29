#include <stdlib.h>
#include <unistd.h>
#include <stdio.h>
#include <pthread.h>
#include <semaphore.h>

#define N 3
#define R_NUM 5
#define W_NUM 2

static char shared_data = 'a';
int readers_count = 0;

sem_t rw_sem;
sem_t cnt_sem;

void *reader(void* arg){
	int id = *(int*)arg;
	for (int i = 0; i < N; i++){
		sem_wait(&cnt_sem);
		readers_count++;
		if (readers_count == 1){
			sem_wait(&rw_sem);
		}
		sem_post(&cnt_sem);

		printf("reader_%d read %c\n", id, shared_data);
		usleep(100000);

		sem_wait(&cnt_sem);
		readers_count--;
		if (readers_count == 0){
			sem_post(&rw_sem);
		}
		sem_post(&cnt_sem);

		usleep(50000);
	}
}

void *writer(void* arg){
	int id = *(int*)arg;
	for (int i = 0; i < N; i++){
		sem_wait(&rw_sem);

		shared_data = 'a' + (shared_data - 'a' + 1) % 26;
		printf("\twriter_%d wrote %c\n", id, shared_data);
		usleep(150000);

		sem_post(&rw_sem);
		usleep(100000);
	}
}

int main(void){
	pthread_t readers[R_NUM], writers[W_NUM];
	int r_ids[R_NUM], w_ids[W_NUM];

	sem_init(&rw_sem, 0, 1);
	sem_init(&cnt_sem, 0, 1);

	for (int i = 0; i < R_NUM; i++) {
		r_ids[i] = i + 1;
		pthread_create(&readers[i], NULL, reader, &r_ids[i]);
	}
	for (int i = 0; i < W_NUM; i++) {
		w_ids[i] = i + 1;
		pthread_create(&writers[i], NULL, writer, &w_ids[i]);
	}

	for (int i = 0; i < R_NUM; i++) 
		pthread_join(readers[i], NULL);
	for (int i = 0; i < W_NUM; i++) 
		pthread_join(writers[i], NULL);

	sem_destroy(&rw_sem);
	sem_destroy(&cnt_sem);

	printf("done\n");
	return 0;
}
