#!/usr/bin/env bash
set -e
git -C out/sdk-android-src checkout -- include/rex/string/numeric.h include/rex/logging/types.h
sed -i '1s/^/#include <chrono>\n/' out/sdk-android-src/include/rex/logging/types.h
python3 - << 'PY'
f = "out/sdk-android-src/include/rex/string/numeric.h"
t = open(f).read()

out = []
i = 0
count = 0
while i < len(t):
    idx = t.find("std::from_chars(", i)
    if idx == -1:
        out.append(t[i:])
        break
    out.append(t[i:idx])
    p_start = idx + len("std::from_chars(")
    depth = 1
    j = p_start
    args = []
    arg_start = p_start
    while j < len(t) and depth > 0:
        if t[j] == '(':
            depth += 1
        elif t[j] == ')':
            depth -= 1
            if depth == 0:
                args.append(t[arg_start:j].strip())
        elif t[j] == ',' and depth == 1:
            args.append(t[arg_start:j].strip())
            arg_start = j + 1
        j += 1
    if len(args) == 4:
        a0, a1, a2, _ = args
        rep = f"""([&]() -> std::from_chars_result {{
    std::string tmp({a0}, ({a1}) - ({a0}));
    char* endp = nullptr;
    {a2} = static_cast<std::remove_reference_t<decltype({a2})>>(std::strtod(tmp.c_str(), &endp));
    if (endp != tmp.c_str()) return {{({a0}) + (endp - tmp.c_str()), std::errc{{}}}};
    return {{{a0}, std::errc::invalid_argument}};
  }}())"""
        out.append(rep)
        count += 1
    else:
        out.append(t[idx:j])
    i = j

assert count >= 1, "No se encontraron llamadas de 4 argumentos"
open(f, "w").write("".join(out))
print(f"Parche aplicado en {count} llamadas")
PY
git -C out/sdk-android-src checkout -- include/rex/chrono/chrono.h
python3 - << 'PY'
file_path = "out/sdk-android-src/include/rex/chrono/chrono.h"
t = open(file_path).read()

first_spec = t.find("clock_time_conversion<::rex::chrono::WinSystemClock")
second_spec = t.find("clock_time_conversion<::rex::chrono::XSystemClock")
assert first_spec != -1 and second_spec != -1, "No se encontraron las especializaciones en chrono.h"

start = t.rfind("template", 0, first_spec)
end = t.find("};", second_spec)
assert start != -1 and end != -1, "No se encontraron los límites template / }; en chrono.h"

t = t[:start] + "#if 0 // Disabled clock_time_conversion specializations for libc++\n" + t[start:end+2] + "\n#endif\n" + t[end+2:]
open(file_path, "w").write(t)
print("Especializaciones clock_time_conversion en chrono.h desactivadas limpiamente")
PY
git -C out/sdk-android-src checkout -- include/rex/chrono/chrono_steady_cast.h src/core/threading_posix.cpp
python3 - << 'PY'
# 1. Desactivar clock_time_conversion en chrono_steady_cast.h
f1 = "out/sdk-android-src/include/rex/chrono/chrono_steady_cast.h"
t1 = open(f1).read()
s1 = t1.find("clock_time_conversion<::rex::chrono::WinSystemClock")
s2 = t1.find("clock_time_conversion<std::chrono::steady_clock")
assert s1 != -1 and s2 != -1, "No se encontraron especializaciones en chrono_steady_cast.h"
start = t1.rfind("template", 0, s1)
end = t1.find("};", s2)
t1 = t1[:start] + "#if 0 // Disabled clock_time_conversion for libc++\n" + t1[start:end+2] + "\n#endif\n" + t1[end+2:]
open(f1, "w").write(t1)

# 2. Reemplazar std::chrono::clock_cast<GClock_>(due_time) en threading_posix.cpp
f2 = "out/sdk-android-src/src/core/threading_posix.cpp"
t2 = open(f2).read()
old_call = "std::chrono::clock_cast<GClock_>(due_time)"
new_call = "(GClock_::now() + std::chrono::duration_cast<typename GClock_::duration>(due_time - std::remove_cvref_t<decltype(due_time)>::clock::now()))"
assert old_call in t2, "No se encontró clock_cast en threading_posix.cpp"
t2 = t2.replace(old_call, new_call)
open(f2, "w").write(t2)
print("Parches en chrono_steady_cast.h y threading_posix.cpp aplicados correctamente")
PY
git -C out/sdk-android-src checkout -- src/system/xtimer.cpp
python3 - << 'PY'
import glob

for path in glob.glob("out/sdk-android-src/src/**/*.cpp", recursive=True):
    t = open(path).read()
    if "std::chrono::clock_cast<" not in t:
        continue
    out = []
    i = 0
    changed = False
    while i < len(t):
        idx = t.find("std::chrono::clock_cast<", i)
        if idx == -1:
            out.append(t[i:])
            break
        out.append(t[i:idx])
        gt = t.find(">(", idx + len("std::chrono::clock_cast<"))
        target_clock = t[idx + len("std::chrono::clock_cast<"):gt].strip()
        p_start = gt + 2
        depth = 1
        j = p_start
        while j < len(t) and depth > 0:
            if t[j] == '(':
                depth += 1
            elif t[j] == ')':
                depth -= 1
            j += 1
        expr = t[p_start:j-1].strip()
        rep = f"({target_clock}::now() + std::chrono::duration_cast<typename {target_clock}::duration>(({expr}) - std::remove_cvref_t<decltype({expr})>::clock::now()))"
        out.append(rep)
        changed = True
        i = j
    if changed:
        open(path, "w").write("".join(out))
        print("Parcheado clock_cast en:", path)
PY
git -C out/sdk-android-src checkout -- src/system/xtimer.cpp
python3 - << 'PY'
import glob

for path in glob.glob("out/sdk-android-src/src/**/*.cpp", recursive=True):
    t = open(path).read()
    if "std::chrono::clock_cast<" not in t:
        continue
    out = []
    i = 0
    changed = False
    while i < len(t):
        idx = t.find("std::chrono::clock_cast<", i)
        if idx == -1:
            out.append(t[i:])
            break
        out.append(t[i:idx])
        gt = t.find(">(", idx + len("std::chrono::clock_cast<"))
        target_clock = t[idx + len("std::chrono::clock_cast<"):gt].strip()
        p_start = gt + 2
        depth = 1
        j = p_start
        while j < len(t) and depth > 0:
            if t[j] == '(':
                depth += 1
            elif t[j] == ')':
                depth -= 1
            j += 1
        expr = t[p_start:j-1].strip()
        rep = f"({target_clock}::now() + std::chrono::duration_cast<typename {target_clock}::duration>(({expr}) - std::remove_cvref_t<decltype({expr})>::clock::now()))"
        out.append(rep)
        changed = True
        i = j
    if changed:
        open(path, "w").write("".join(out))
        print("Parcheado clock_cast en:", path)
PY
python3 - << 'PY'
f = "out/sdk-android-src/src/core/threading_posix.cpp"
t = open(f).read()
shim = """#ifdef __ANDROID__
#include <pthread.h>
#ifndef PTHREAD_MUTEX_ROBUST
#define PTHREAD_MUTEX_ROBUST 0
#endif
static inline int pthread_mutexattr_setrobust(pthread_mutexattr_t*, int) { return 0; }
static inline int pthread_mutex_consistent(pthread_mutex_t*) { return 0; }
#endif
"""
if "pthread_mutex_consistent(pthread_mutex_t*)" not in t:
    open(f, "w").write(shim + t)
    print("Shim de pthread robust añadido para Android en threading_posix.cpp")
PY
