/* What git's Makefile states by words for this system. */
#define GIT_HOST_CPU "openkal"
#define USE_CURL_FOR_IMAP_SEND
#define NO_OPENSSL
#define NO_GETTEXT
#define SUPPORTS_SIMPLE_IPC
#define SHA1_DC
#define SHA1DC_NO_STANDARD_INCLUDES
#define SHA1DC_INIT_SAFE_HASH_DEFAULT 0
#define SHA1DC_CUSTOM_INCLUDE_SHA1_C "git-compat-util.h"
#define SHA1DC_CUSTOM_INCLUDE_UBC_CHECK_C "git-compat-util.h"
#define SHA256_BLK
#define HAVE_PATHS_H
#define HAVE_DEV_TTY
#define HAVE_CLOCK_GETTIME
#define HAVE_CLOCK_MONOTONIC
#define HAVE_GETDELIM
#define HAVE_GETENTROPY
#define HAVE_SYSINFO
#define RUNTIME_PREFIX
#define SHELL_PATH "sh"
#define PAGER_ENV "LESS=FRX LV=-c"
#define DEFAULT_GIT_TEMPLATE_DIR "share/git-core/templates"
#define GIT_EXEC_PATH "libexec/git-core"
#define FALLBACK_RUNTIME_PREFIX "/"
#define BINDIR "bin"
#define GIT_LOCALE_PATH "share/locale"
#define GIT_HTML_PATH "share/doc/git-doc"
#define GIT_MAN_PATH "share/man"
#define GIT_INFO_PATH "share/info"
#define ETC_GITCONFIG "etc/gitconfig"
#define ETC_GITATTRIBUTES "etc/gitattributes"
#define GAWK   /* compat/regex */
#define NO_MBSUPPORT
/* No process leaves its session in an image: maintenance runs before the command ends (setup.c, daemonize). */
#define NO_POSIX_GOODIES
