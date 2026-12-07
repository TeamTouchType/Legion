/*
 * Legion macOS launcher (owner, 7 Dec 2026: the Steam overlay when Legion is opened from Finder).
 *
 * On macOS the Steam client adds its overlay only to games it launches itself: it starts them with
 * DYLD_INSERT_LIBRARIES pointing at its gameoverlayrenderer.dylib. Legion opened from Finder (or any other way)
 * never got it, so the overlay (and the invite dialog) were missing although Steam was running.
 *
 * This launcher is the bundle's CFBundleExecutable (Contents/MacOS/<game>-launch). It adds the current user's
 * Steam overlay library to DYLD_INSERT_LIBRARIES when Steam is installed and the overlay is not already there
 * (Steam launched us), then replaces itself with the real game executable next to it (Contents/MacOS/<game>, the
 * name without "-launch") through execv: same process, same arguments, so the Dock, Godot's pck lookup
 * (Resources/<game>.pck) and the telemetry channel (the executable name) are unchanged. Without Steam it only
 * starts the game. The game executable is signed with com.apple.security.cs.allow-dyld-environment-variables and
 * disable-library-validation (tools/export_all.py), which is what lets dyld load the library.
 *
 * Built universal (arm64 + x86_64) by tools/export_all.py with clang. Uses only libc and dyld.
 */
#include <errno.h>
#include <limits.h>
#include <mach-o/dyld.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#define SUFFIX "-launch"
#define OVERLAY_IN_HOME "/Library/Application Support/Steam/Steam.AppBundle/Steam/Contents/MacOS/gameoverlayrenderer.dylib"
#define OVERLAY_NAME "gameoverlayrenderer"

int main(int argc, char **argv) {
    (void)argc;
    char self[PATH_MAX];
    uint32_t size = sizeof self;
    if (_NSGetExecutablePath(self, &size) != 0) {
        fprintf(stderr, "Legion launcher: executable path too long\n");
        return 1;
    }
    char game[PATH_MAX];
    if (realpath(self, game) == NULL) {
        strncpy(game, self, sizeof game - 1);
        game[sizeof game - 1] = '\0';
    }
    size_t n = strlen(game), s = strlen(SUFFIX);
    if (n <= s || strcmp(game + n - s, SUFFIX) != 0) {
        fprintf(stderr, "Legion launcher: %s does not end in %s\n", game, SUFFIX);
        return 1;
    }
    game[n - s] = '\0';

    const char *home = getenv("HOME");
    const char *current = getenv("DYLD_INSERT_LIBRARIES");
    if (home != NULL && (current == NULL || strstr(current, OVERLAY_NAME) == NULL)) {
        char overlay[PATH_MAX];
        int len = snprintf(overlay, sizeof overlay, "%s%s", home, OVERLAY_IN_HOME);
        if (len > 0 && (size_t)len < sizeof overlay && access(overlay, R_OK) == 0) {
            if (current != NULL && current[0] != '\0') {
                char joined[PATH_MAX * 2];
                snprintf(joined, sizeof joined, "%s:%s", current, overlay);
                setenv("DYLD_INSERT_LIBRARIES", joined, 1);
            } else {
                setenv("DYLD_INSERT_LIBRARIES", overlay, 1);
            }
        }
    }
    argv[0] = game;
    execv(game, argv);
    fprintf(stderr, "Legion launcher: cannot start %s: %s\n", game, strerror(errno));
    return 1;
}
