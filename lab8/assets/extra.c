#include <stdlib.h>
#include <unistd.h>
#include <stdio.h>
#include <string.h>
#include <fcntl.h>
#include <libgen.h>
#include <limits.h>
#include <sys/types.h>
#include <sys/ipc.h>
#include <sys/sem.h>
#include <sys/stat.h>

#define N 3
#define R_NUM 5
#define W_NUM 2

#define RES_FILE "ssr_counter.txt"
#define KEY_NAME "ssr_semkey"
#define KEY_ID   'S'

#define SEM_LOCK 0

static int semid = -1;

static char exe_dir[PATH_MAX];
static char res_path[PATH_MAX];
static char key_path[PATH_MAX];

// P (wait): sem_op = -1
static void P(int idx){
	struct sembuf op = { .sem_num = idx, .sem_op = -1, .sem_flg = 0 };
	if (semop(semid, &op, 1) == -1){
		perror("semop P");
		exit(1);
	}
}

// V (post): sem_op = +1
static void V(int idx){
	struct sembuf op = { .sem_num = idx, .sem_op = +1, .sem_flg = 0 };
	if (semop(semid, &op, 1) == -1){
		perror("semop V");
		exit(1);
	}
}

static int init_paths(void){
	char buf[PATH_MAX];
	ssize_t n = readlink("/proc/self/exe", buf, sizeof(buf) - 1);
	if (n == -1){
		perror("readlink");
		return -1;
	}
	buf[n] = '\0';

	char tmp[PATH_MAX];
	strncpy(tmp, buf, sizeof(tmp) - 1);
	tmp[sizeof(tmp) - 1] = '\0';
	strncpy(exe_dir, dirname(tmp), sizeof(exe_dir) - 1);
	exe_dir[sizeof(exe_dir) - 1] = '\0';

	snprintf(res_path, sizeof(res_path), "%.*s/%s",
		(int)(sizeof(res_path) - sizeof("/" RES_FILE)), exe_dir, RES_FILE);
	snprintf(key_path, sizeof(key_path), "%.*s/%s",
		(int)(sizeof(key_path) - sizeof("/" KEY_NAME)), exe_dir, KEY_NAME);
	return 0;
}

static int ensure_file(const char *path){
	int fd = open(path, O_CREAT, 0666);
	if (fd == -1){
		perror(path);
		return -1;
	}
	close(fd);
	return 0;
}

static int open_semaphores(void){
	key_t key = ftok(key_path, KEY_ID);
	if (key == -1){
		perror("ftok");
		return -1;
	}

	semid = semget(key, 1, 0666);
	if (semid == -1){
		semid = semget(key, 1, IPC_CREAT | 0666);
		if (semid == -1){
			perror("semget");
			return -1;
		}
		if (semctl(semid, SEM_LOCK, SETVAL, 1) == -1){
			perror("semctl SETVAL");
			return -1;
		}
	}
	return 0;
}

static int read_value(void){
	int fd = open(res_path, O_RDONLY);
	if (fd == -1)
		return 'a';
	int val = 0;
	if (read(fd, &val, sizeof(val)) != sizeof(val))
		val = 'a';
	close(fd);
	return val;
}

static void write_value(int val){
	int fd = open(res_path, O_WRONLY | O_CREAT | O_TRUNC, 0666);
	if (fd == -1){
		perror("open write");
		return;
	}
	if (write(fd, &val, sizeof(val)) != sizeof(val))
		perror("write");
	close(fd);
}

static void run_writer(void){
	for (int w = 0; w < W_NUM; w++){
		for (int i = 0; i < N; i++){
			P(SEM_LOCK);
			int v = read_value();
			v = 'a' + (v - 'a' + 1) % 26;
			write_value(v);
			printf("\twriter_%d wrote '%c'\n", w + 1, v);
			V(SEM_LOCK);
			usleep(200000);
		}
	}
}

static void run_reader(void){
	for (int r = 0; r < R_NUM; r++){
		for (int i = 0; i < N; i++){
			P(SEM_LOCK);
			int v = read_value();
			printf("reader_%d read '%c'\n", r + 1, v);
			V(SEM_LOCK);
			usleep(150000);
		}
	}
}

int main(int argc, char **argv){
	if (argc < 2 || (argv[1][0] != 'r' && argv[1][0] != 'w')){
		fprintf(stderr, "usage: %s r|w\n", argv[0]);
		return 1;
	}

	if (init_paths() == -1)
		return 1;
	if (ensure_file(key_path) == -1)
		return 1;
	if (ensure_file(res_path) == -1)
		return 1;
	if (open_semaphores() == -1)
		return 1;

	if (argv[1][0] == 'w')
		run_writer();
	else
		run_reader();

	// if (argv[1][0] == 'w')
	// 	semctl(semid, 0, IPC_RMID);
	return 0;
}
