/* `timeout` of the image, in place of coreutils/timeout.c. Upstream's lets a grandchild end the program from outside. An
 * image may end what it has started and nothing else, so the program is this one's child here, and this one waits for it.
 * Whatever signal it is sent ends the child for good: nothing is left for -k to end. */
#include "libbb.h"
#include <spawn.h>

static pid_t child;
static int how;
static volatile sig_atomic_t over;

static void end_child(int sig UNUSED_PARAM)
{
	over = 1;
	kill(child, how);
}

int timeout_main(int argc, char **argv) MAIN_EXTERNALLY_VISIBLE;
int timeout_main(int argc UNUSED_PARAM, char **argv)
{
	const char *opt_s = "TERM";
	char *opt_k = NULL;
	struct itimerval bound = { { 0, 0 }, { 0, 0 } };
	duration_t secs;
	int status, failed;

	getopt32(argv, "+s:k:", &opt_s, &opt_k);
	how = get_signum(opt_s);
	if (how < 0)
		bb_error_msg_and_die("unknown signal '%s'", opt_s);
	if (opt_k)
		parse_duration_str(opt_k);   /* a wrong one is said */
	argv += optind;
	if (!argv[0] || !argv[1])
		bb_show_usage();
	secs = parse_duration_str(*argv++);
	bound.it_value.tv_sec = secs;
	bound.it_value.tv_usec = (secs - bound.it_value.tv_sec) * 1000000;

	failed = posix_spawnp(&child, argv[0], NULL, NULL, argv, environ);
	if (failed) {
		bb_error_msg("can't execute '%s': %s", argv[0], strerror(failed));
		return failed == ENOENT ? 127 : 126;
	}
	signal(SIGALRM, end_child);
	setitimer(ITIMER_REAL, &bound, NULL);
	while (waitpid(child, &status, 0) < 0 && errno == EINTR)
		continue;
	if (over)
		return 128 + how;
	return WIFSIGNALED(status) ? 128 + WTERMSIG(status) : WEXITSTATUS(status);
}
