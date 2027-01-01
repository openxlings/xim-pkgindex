/*
 * The start of git as an image of openkal. Its directories are beside the image (RUNTIME_PREFIX), whose path is what
 * openkal says of it: argv[0] is a name, and /proc/self/exe is the program that started the image.
 */
#define main common_main
#include "common-main.c"
#undef main
#include <openkal/env.h>
#include "strbuf.h"

int cmd_main_of_git(int argc, const char **argv);
int cmd_main_of_remote(int argc, const char **argv);
int cmd_main_of_envsubst(int argc, const char **argv);

int cmd_main(int argc, const char **argv)
{
	const char *helper;

	if (argc > 1 && skip_prefix(argv[1], "remote-", &helper) &&
	    (!strcmp(helper, "http") || !strcmp(helper, "https") || !strcmp(helper, "ftp") || !strcmp(helper, "ftps")))
		return cmd_main_of_remote(argc - 1, argv + 1);
	if (argc > 1 && !strcmp(argv[1], "sh-i18n--envsubst"))
		return cmd_main_of_envsubst(argc - 1, argv + 1);
	return cmd_main_of_git(argc, argv);
}

int main(int argc, const char **argv)
{
	static char path[4096];
	kal_intptr n = kal_env_image(path, sizeof(path) - 1);

	if (n > 0 && n < (kal_intptr)sizeof(path) && argc > 0) {
		/* `git-upload-pack` is a name of git's that says what it does: it stays, in the image's directory. */
		const char *name = find_last_dir_sep(argv[0]) ? find_last_dir_sep(argv[0]) + 1 : argv[0];
		char *slash;
		path[n] = 0;
		slash = strrchr(path, '/');
		argv[0] = starts_with(name, "git-") ? xstrfmt("%.*s%s", (int)(slash ? slash - path + 1 : 0), path, name)
			: slash ? path : xstrfmt("./%s", path);
	}
	return common_main(argc, argv);
}
