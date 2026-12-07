// barstats: one resident process that feeds the Lua bar config.
//
// Reads everything in-process (no child processes) and sends SketchyBar
// events over its mach port:
//   cpu_update      total=<0-100>                       every 5 s
//   mem_update      free=<0-100>                        every 15 s
//   battery_update  pct=<0-100|-1> ac=<0|1>             every 10 s, on change
//   badge_update    slack=<label> outlook=<label>       every 5 s, on change
//   tz_update       offset=<seconds east of UTC>        every 60 s, on change
//
// Exits when its parent (the Lua config) goes away or SketchyBar is gone.
// Started from sketchybarrc; built by the makefile next to this file.
// sketchybar.h is FelixKratz's mach helper from github.com/FelixKratz/dotfiles.

#import <AppKit/AppKit.h>
#include <IOKit/ps/IOPowerSources.h>
#include <IOKit/ps/IOPSKeys.h>
#include <dlfcn.h>
#include <mach/mach.h>
#include <sys/sysctl.h>
#include <time.h>
#include <unistd.h>
#include "sketchybar.h"

#define SECOND_TZ "America/New_York"

static void trigger(const char *fmt, ...) {
  char msg[512];
  va_list ap;
  va_start(ap, fmt);
  vsnprintf(msg, sizeof(msg), fmt, ap);
  va_end(ap);
  sketchybar(msg);  // exits the process if SketchyBar is not running
}

// ---- CPU: share of non-idle ticks since the previous sample ----------------
static int cpu_total(void) {
  static host_cpu_load_info_data_t prev;
  static bool has_prev = false;
  host_cpu_load_info_data_t cur;
  mach_msg_type_number_t count = HOST_CPU_LOAD_INFO_COUNT;
  if (host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO,
                      (host_info_t)&cur, &count) != KERN_SUCCESS) return -1;
  int load = -1;
  if (has_prev) {
    uint64_t busy = 0, all = 0;
    for (int s = 0; s < CPU_STATE_MAX; s++) {
      uint32_t d = cur.cpu_ticks[s] - prev.cpu_ticks[s];
      all += d;
      if (s != CPU_STATE_IDLE) busy += d;
    }
    if (all) load = (int)(busy * 100 / all);
  }
  prev = cur;
  has_prev = true;
  return load;
}

// ---- Memory: same number as memory_pressure's "free percentage" ------------
static int mem_free(void) {
  int level = -1;
  size_t size = sizeof(level);
  if (sysctlbyname("kern.memorystatus_level", &level, &size, NULL, 0) != 0) return -1;
  return level;
}

// ---- Battery ---------------------------------------------------------------
static void battery(int *pct, int *ac) {
  *pct = -1;
  *ac = 1;
  CFTypeRef info = IOPSCopyPowerSourcesInfo();
  if (!info) return;
  CFStringRef src = IOPSGetProvidingPowerSourceType(info);
  *ac = src && CFEqual(src, CFSTR(kIOPMACPowerKey));
  CFArrayRef list = IOPSCopyPowerSourcesList(info);
  for (CFIndex i = 0; list && i < CFArrayGetCount(list); i++) {
    CFDictionaryRef ps = IOPSGetPowerSourceDescription(info, CFArrayGetValueAtIndex(list, i));
    if (!ps) continue;
    CFStringRef type = CFDictionaryGetValue(ps, CFSTR(kIOPSTypeKey));
    if (!type || !CFEqual(type, CFSTR(kIOPSInternalBatteryType))) continue;
    int cur = 0, max = 0;
    CFNumberRef n;
    if ((n = CFDictionaryGetValue(ps, CFSTR(kIOPSCurrentCapacityKey)))) CFNumberGetValue(n, kCFNumberIntType, &cur);
    if ((n = CFDictionaryGetValue(ps, CFSTR(kIOPSMaxCapacityKey)))) CFNumberGetValue(n, kCFNumberIntType, &max);
    if (max > 0) *pct = cur * 100 / max;
    break;
  }
  if (list) CFRelease(list);
  CFRelease(info);
}

// ---- Dock badges (the StatusLabel lsappinfo prints), via LaunchServices -----
typedef CFTypeRef (*asn_with_pid_fn)(CFAllocatorRef, pid_t);
typedef CFTypeRef (*copy_info_item_fn)(int, CFTypeRef, CFStringRef);
static asn_with_pid_fn asn_with_pid;
static copy_info_item_fn copy_info_item;

static void badge(NSString *bundle, char *out, size_t len) {
  out[0] = '\0';
  if (!asn_with_pid || !copy_info_item) return;
  NSArray *apps = [NSRunningApplication runningApplicationsWithBundleIdentifier:bundle];
  if (!apps.count) return;
  CFTypeRef asn = asn_with_pid(kCFAllocatorDefault, ((NSRunningApplication *)apps[0]).processIdentifier);
  if (!asn) return;
  CFTypeRef item = copy_info_item(-2 /* kLSDefaultSessionID */, asn, CFSTR("StatusLabel"));
  if (item && CFGetTypeID(item) == CFDictionaryGetTypeID()) {
    CFTypeRef label = CFDictionaryGetValue(item, CFSTR("label"));
    if (label && CFGetTypeID(label) == CFStringGetTypeID())
      CFStringGetCString(label, out, len, kCFStringEncodingUTF8);
  }
  if (item) CFRelease(item);
  CFRelease(asn);
  // The label goes inside single quotes in the trigger message; keep it plain.
  for (char *p = out; *p; p++)
    if (*p == '\'' || *p == '"' || *p == ' ') *p = '_';
}

// ---- UTC offset of the second clock's time zone ------------------------------
static long tz_offset(void) {
  const char *old = getenv("TZ");
  char saved[128] = "";
  if (old) snprintf(saved, sizeof(saved), "%s", old);
  setenv("TZ", SECOND_TZ, 1);
  tzset();
  time_t now = time(NULL);
  struct tm tm;
  localtime_r(&now, &tm);
  if (old) setenv("TZ", saved, 1); else unsetenv("TZ");
  tzset();
  return tm.tm_gmtoff;
}

// ---- main loop: one 1 s timer on the run loop ---------------------------------
static void tick(CFRunLoopTimerRef timer, void *info) {
  static long n = 0;
  static int last_pct = -2, last_ac = -2;
  static long last_off = LONG_MIN;
  static char last_slack[32] = "\x01", last_outlook[32] = "\x01";

  if (getppid() == 1) exit(0);

  if (n % 5 == 0) {
    int load = cpu_total();
    if (load >= 0) trigger("--trigger cpu_update total=%d", load);

    char slack[32], outlook[32];
    @autoreleasepool {
      badge(@"com.tinyspeck.slackmacgap", slack, sizeof(slack));
      badge(@"com.microsoft.Outlook", outlook, sizeof(outlook));
    }
    if (strcmp(slack, last_slack) || strcmp(outlook, last_outlook)) {
      trigger("--trigger badge_update slack='%s' outlook='%s'", slack, outlook);
      strcpy(last_slack, slack);
      strcpy(last_outlook, outlook);
    }
  }
  if (n % 15 == 0) {
    int free = mem_free();
    if (free >= 0) trigger("--trigger mem_update free=%d", free);
  }
  if (n % 10 == 0) {
    int pct, ac;
    battery(&pct, &ac);
    if (pct != last_pct || ac != last_ac) {
      trigger("--trigger battery_update pct=%d ac=%d", pct, ac);
      last_pct = pct;
      last_ac = ac;
    }
  }
  if (n % 60 == 0) {
    long off = tz_offset();
    if (off != last_off) {
      trigger("--trigger tz_update offset=%ld", off);
      last_off = off;
    }
  }
  n++;
}

int main(void) {
  alarm(0);  // sbar.exec arms a 60 s alarm in the child; clear it
  @autoreleasepool {
    void *ls = dlopen("/System/Library/Frameworks/CoreServices.framework/CoreServices", RTLD_LAZY);
    if (ls) {
      asn_with_pid = (asn_with_pid_fn)dlsym(ls, "_LSASNCreateWithPid");
      copy_info_item = (copy_info_item_fn)dlsym(ls, "_LSCopyApplicationInformationItem");
    }
    // The events themselves are added by sketchybarrc before items subscribe.
    cpu_total();  // first sample, so the first cpu_update has a delta
    CFRunLoopTimerRef t = CFRunLoopTimerCreate(NULL, CFAbsoluteTimeGetCurrent() + 1.0, 1.0,
                                               0, 0, tick, NULL);
    CFRunLoopAddTimer(CFRunLoopGetMain(), t, kCFRunLoopDefaultMode);
    CFRunLoopRun();
  }
  return 0;
}
