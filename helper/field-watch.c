/* field-watch: tells HyprVim when a text field gains or loses the focus.
 *
 * Usage: field-watch <owner_file> <token> <run> <supervisor_pid>
 *   owner_file: names the token of the HyprVim that wants reports; field-watch ends when it names another or is gone
 *   token, run: sent back with every report, so that HyprVim can drop one from an older helper
 *   supervisor_pid: the process that started this one and reports its crash
 *
 * It registers as the input method of the compositor in WAYLAND_DISPLAY, because only an input method is told about text
 * fields. The compositor then also sends the text around the caret that the app shares, which can be a password, and
 * there is no way to decline it. So nothing here may read, keep or print that text, and no request that types into an app
 * or grabs the keyboard may be added. */
#define _GNU_SOURCE
#include <errno.h>
#include <poll.h>
#include <signal.h>
#include <spawn.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/inotify.h>
#include <sys/prctl.h>
#include <sys/signalfd.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>

#include "input-method-client.h"

/* scripts/hyprvim-field-watch decides by these whether to start the helper again. */
enum exit_status {
  EXIT_NOT_WANTED = 0,
  EXIT_FAILED = 1,
  EXIT_SLOT_TAKEN = 3,
};

/* Moving from one field to the next is reported as a loss and then a gain. */
#define LOST_HOLD_MS 50

#define SHUTDOWN_LIMIT_S 5

struct watcher {
  const char *owner_file, *token;
  int run;
  struct wl_seat *seat;
  struct zwp_input_method_manager_v2 *manager;
  bool is_slot_taken;
  bool has_field;
  int64_t lost_at_ms;
  bool reported_field;
  pid_t report_pid; /* 0 while no report is under way */
};

static int64_t now_ms(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return (int64_t)t.tv_sec * 1000 + t.tv_nsec / 1000000;
}

static void on_activate(void *data, struct zwp_input_method_v2 *input_method) {
  (void)input_method;
  ((struct watcher *)data)->has_field = true;
}

/* Does not wait for the `done` that the protocol asks for, because Hyprland can leave it out when an app dies. */
static void on_deactivate(void *data, struct zwp_input_method_v2 *input_method) {
  (void)input_method;
  struct watcher *watcher = data;
  watcher->has_field = false;
  watcher->lost_at_ms = now_ms();
}

static void ignore_surrounding_text(void *data, struct zwp_input_method_v2 *input_method, const char *text,
                                    uint32_t cursor, uint32_t anchor) {
  (void)data, (void)input_method, (void)text, (void)cursor, (void)anchor;
}

static void ignore_text_change_cause(void *data, struct zwp_input_method_v2 *input_method, uint32_t cause) {
  (void)data, (void)input_method, (void)cause;
}

static void ignore_content_type(void *data, struct zwp_input_method_v2 *input_method, uint32_t hint, uint32_t purpose) {
  (void)data, (void)input_method, (void)hint, (void)purpose;
}

static void ignore_done(void *data, struct zwp_input_method_v2 *input_method) {
  (void)data, (void)input_method;
}

static void on_unavailable(void *data, struct zwp_input_method_v2 *input_method) {
  (void)input_method;
  ((struct watcher *)data)->is_slot_taken = true;
}

static const struct zwp_input_method_v2_listener input_method_listener = {
    .activate = on_activate,
    .deactivate = on_deactivate,
    .surrounding_text = ignore_surrounding_text,
    .text_change_cause = ignore_text_change_cause,
    .content_type = ignore_content_type,
    .done = ignore_done,
    .unavailable = on_unavailable,
};

static void on_global(void *data, struct wl_registry *registry, uint32_t name, const char *interface, uint32_t version) {
  (void)version;
  struct watcher *watcher = data;
  if (strcmp(interface, wl_seat_interface.name) == 0 && !watcher->seat)
    watcher->seat = wl_registry_bind(registry, name, &wl_seat_interface, 1);
  else if (strcmp(interface, zwp_input_method_manager_v2_interface.name) == 0)
    watcher->manager = wl_registry_bind(registry, name, &zwp_input_method_manager_v2_interface, 1);
}

static void on_global_remove(void *data, struct wl_registry *registry, uint32_t name) {
  (void)data, (void)registry, (void)name;
}

static const struct wl_registry_listener registry_listener = {.global = on_global, .global_remove = on_global_remove};

static bool is_wanted(const struct watcher *watcher) {
  FILE *file = fopen(watcher->owner_file, "re");
  if (!file) return false;
  char owner[128] = "";
  bool has_owner = fgets(owner, sizeof owner, file) != NULL;
  fclose(file);
  owner[strcspn(owner, "\n")] = '\0';
  return has_owner && strcmp(owner, watcher->token) == 0;
}

/* Start telling HyprVim the current state. The caller waits for one report to end before it starts the next, because two
 * hyprctl calls can overtake each other. */
static bool start_report(struct watcher *watcher) {
  extern char **environ;
  char call[256];
  int length = snprintf(call, sizeof call, "_hv_field_report('%s', %d, %s)", watcher->token, watcher->run,
                        watcher->has_field ? "true" : "false");
  if (length < 0 || (size_t)length >= sizeof call) return false;

  char *arguments[] = {"hyprctl", "eval", call, NULL};
  sigset_t no_signals;
  sigemptyset(&no_signals);
  posix_spawnattr_t attributes;
  posix_spawnattr_init(&attributes);
  posix_spawnattr_setflags(&attributes, POSIX_SPAWN_SETSIGMASK);
  posix_spawnattr_setsigmask(&attributes, &no_signals);
  int error = posix_spawnp(&watcher->report_pid, "hyprctl", NULL, &attributes, arguments, environ);
  posix_spawnattr_destroy(&attributes);
  if (error) {
    watcher->report_pid = 0;
    return false;
  }
  watcher->reported_field = watcher->has_field;
  return true;
}

/* Collect the report under way. False when HyprVim did not take it. */
static bool finish_report(struct watcher *watcher, int wait_options) {
  if (!watcher->report_pid) return true;
  int status;
  pid_t ended = waitpid(watcher->report_pid, &status, wait_options);
  if (ended == 0 || (ended < 0 && errno == EINTR)) return true;
  watcher->report_pid = 0;
  return ended > 0 && WIFEXITED(status) && WEXITSTATUS(status) == 0;
}

/* Start a report if one is due. Sets how long poll() may wait for the next one; -1 is until something happens. */
static bool report_if_due(struct watcher *watcher, int *wait_ms) {
  *wait_ms = -1;
  if (watcher->report_pid || watcher->has_field == watcher->reported_field) return true;
  if (!watcher->has_field) {
    int64_t remaining_ms = watcher->lost_at_ms + LOST_HOLD_MS - now_ms();
    if (remaining_ms > 0) {
      *wait_ms = (int)remaining_ms;
      return true;
    }
  }
  return start_report(watcher);
}

static enum exit_status watch(struct watcher *watcher, struct wl_display *display, int owner_events, int signals) {
  enum { COMPOSITOR, OWNER, SIGNALS };
  struct pollfd sources[] = {
      [COMPOSITOR] = {.fd = wl_display_get_fd(display), .events = POLLIN},
      [OWNER] = {.fd = owner_events, .events = POLLIN},
      [SIGNALS] = {.fd = signals, .events = POLLIN},
  };
  for (;;) {
    if (wl_display_dispatch_pending(display) < 0 || wl_display_flush(display) < 0) return EXIT_FAILED;
    if (watcher->is_slot_taken) return EXIT_SLOT_TAKEN;
    int wait_ms;
    if (!report_if_due(watcher, &wait_ms)) return EXIT_FAILED;

    if (poll(sources, sizeof sources / sizeof *sources, wait_ms) < 0) {
      if (errno == EINTR) continue;
      return EXIT_FAILED;
    }
    if (sources[OWNER].revents) {
      char events[4096] __attribute__((aligned(__alignof__(struct inotify_event))));
      if (read(owner_events, events, sizeof events) < 0 && errno != EINTR) return EXIT_FAILED;
      if (!is_wanted(watcher)) return EXIT_NOT_WANTED;
    }
    if (sources[SIGNALS].revents) {
      struct signalfd_siginfo signal_info;
      if (read(signals, &signal_info, sizeof signal_info) != sizeof signal_info) return EXIT_FAILED;
      if (signal_info.ssi_signo != SIGCHLD) return EXIT_FAILED;
      if (!finish_report(watcher, WNOHANG)) return EXIT_FAILED;
    }
    if (sources[COMPOSITOR].revents && wl_display_dispatch(display) < 0) return EXIT_FAILED;
  }
}

int main(int argc, char **argv) {
  if (argc != 5) {
    fprintf(stderr, "usage: field-watch <owner_file> <token> <run> <supervisor_pid>\n");
    return EXIT_FAILED;
  }
  struct watcher watcher = {.owner_file = argv[1], .token = argv[2], .run = atoi(argv[3])};

  /* libwayland would print the text of every field, and a core dump would hold the latest. */
  unsetenv("WAYLAND_DEBUG");
  prctl(PR_SET_DUMPABLE, 0);

  /* Hyprland may have started this with SIGCHLD ignored, and then no hyprctl call could be waited for. */
  signal(SIGCHLD, SIG_DFL);
  sigset_t handled_signals;
  sigemptyset(&handled_signals);
  sigaddset(&handled_signals, SIGCHLD);
  sigaddset(&handled_signals, SIGTERM);
  sigaddset(&handled_signals, SIGINT);
  sigaddset(&handled_signals, SIGHUP);
  sigprocmask(SIG_BLOCK, &handled_signals, NULL);
  int signals = signalfd(-1, &handled_signals, SFD_CLOEXEC);
  /* Without its supervisor nobody would tell HyprVim about a crash. */
  prctl(PR_SET_PDEATHSIG, SIGTERM);
  bool has_supervisor_ended = getppid() != (pid_t)atol(argv[4]);
  if (has_supervisor_ended) return EXIT_NOT_WANTED;

  int owner_events = inotify_init1(IN_CLOEXEC);
  if (signals < 0 || owner_events < 0) return EXIT_FAILED;
  /* The directory and not the file, whose watch would end with the first removal. */
  char *directory = strdup(watcher.owner_file);
  char *last_slash = directory ? strrchr(directory, '/') : NULL;
  if (!last_slash) return EXIT_FAILED;
  *last_slash = '\0';
  int watch_id = inotify_add_watch(owner_events, directory, IN_CLOSE_WRITE | IN_DELETE | IN_MOVE | IN_DELETE_SELF);
  free(directory);
  if (watch_id < 0) return EXIT_FAILED;
  if (!is_wanted(&watcher)) return EXIT_NOT_WANTED;

  struct wl_display *display = wl_display_connect(NULL);
  if (!display) return EXIT_FAILED;
  wl_registry_add_listener(wl_display_get_registry(display), &registry_listener, &watcher);
  if (wl_display_roundtrip(display) < 0 || !watcher.seat || !watcher.manager) return EXIT_FAILED;
  struct zwp_input_method_v2 *input_method =
      zwp_input_method_manager_v2_get_input_method(watcher.manager, watcher.seat);
  zwp_input_method_v2_add_listener(input_method, &input_method_listener, &watcher);

  enum exit_status status = watch(&watcher, display, owner_events, signals);

  /* A Hyprland that does not answer must not keep the next helper waiting: SIGALRM then ends this process, and the closed
   * connection frees the slot. The supervisor still reports the end. */
  alarm(SHUTDOWN_LIMIT_S);
  if (status == EXIT_FAILED) {
    finish_report(&watcher, 0);
    /* The field may still have the focus. The next run number says that the helper ended, as the supervisor's report does,
     * and keeps this from looking like a field that was left. */
    watcher.run++;
    watcher.has_field = false;
    if (watcher.reported_field && start_report(&watcher)) finish_report(&watcher, 0);
  }
  /* The next helper starts as soon as this one is gone, and must find the slot free. */
  zwp_input_method_v2_destroy(input_method);
  wl_display_roundtrip(display);
  wl_display_disconnect(display);
  return status;
}
