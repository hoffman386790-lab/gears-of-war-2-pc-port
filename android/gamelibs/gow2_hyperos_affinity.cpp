#if defined(__ANDROID__)
#include <dirent.h>
#include <pthread.h>
#include <sched.h>
#include <sys/resource.h>
#include <unistd.h>
#include <algorithm>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <thread>
#include <vector>

namespace {
struct CpuInfo { int id; long max_khz; };

cpu_set_t DetectBigPrimeMask() {
  std::vector<CpuInfo> cpus;
  for (int i = 0; i < 16; ++i) {
    char path[128];
    std::snprintf(path, sizeof(path), "/sys/devices/system/cpu/cpu%d/cpufreq/cpuinfo_max_freq", i);
    FILE* f = std::fopen(path, "r");
    if (!f) continue;
    long khz = 0;
    if (std::fscanf(f, "%ld", &khz) == 1 && khz > 0) cpus.push_back({i, khz});
    std::fclose(f);
  }
  cpu_set_t mask;
  CPU_ZERO(&mask);
  if (cpus.empty()) return mask;
  long min_khz = cpus.front().max_khz;
  for (const auto& c : cpus) min_khz = std::min(min_khz, c.max_khz);
  for (const auto& c : cpus) {
    if (c.max_khz > min_khz) CPU_SET(c.id, &mask);
  }
  return mask;
}

void PinProcessThreads(const cpu_set_t& big_mask) {
  if (CPU_COUNT(&big_mask) == 0) return;
  DIR* dir = opendir("/proc/self/task");
  if (!dir) return;
  struct dirent* ent;
  while ((ent = readdir(dir)) != nullptr) {
    if (ent->d_name[0] < '0' || ent->d_name[0] > '9') continue;
    pid_t tid = static_cast<pid_t>(std::atoi(ent->d_name));
    char comm_path[128], comm[64] = {0};
    std::snprintf(comm_path, sizeof(comm_path), "/proc/self/task/%d/comm", tid);
    if (FILE* cf = std::fopen(comm_path, "r")) {
      std::fgets(comm, sizeof(comm), cf);
      std::fclose(cf);
    }
    if (std::strstr(comm, "Binder") || std::strstr(comm, "Jit") || std::strstr(comm, "HeapTask")) continue;
    sched_setaffinity(tid, sizeof(cpu_set_t), &big_mask);
    setpriority(PRIO_PROCESS, static_cast<id_t>(tid), -6);
  }
  closedir(dir);
}

__attribute__((constructor)) void StartHyperOsAffinityGuard() {
  std::thread([]() {
    pthread_setname_np(pthread_self(), "gow2-affinity");
    cpu_set_t big_mask = DetectBigPrimeMask();
    while (true) {
      PinProcessThreads(big_mask);
      std::this_thread::sleep_for(std::chrono::milliseconds(250));
    }
  }).detach();
}
}  // namespace
#endif
