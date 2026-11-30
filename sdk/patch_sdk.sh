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
git -C out/sdk-android-src checkout -- src/core/timer_queue.cpp
python3 - << 'PY'
f = "out/sdk-android-src/src/core/timer_queue.cpp"
t = open(f).read()
old = ": dispatch_thread_([this](std::stop_token st) { TimerThreadMain(st); })"
new = ": dispatch_thread_([this](std::stop_token st) { this->TimerThreadMain(st); })"
if old in t:
    t = t.replace(old, new)
else:
    import re
    t = re.sub(
        r':\s*dispatch_thread_\(\[this\]\(std::stop_token\s+(\w+)\)\s*\{\s*TimerThreadMain\(\1\);\s*\}\)',
        r': dispatch_thread_(std::bind_front(&TimerQueue::TimerThreadMain, this))',
        t
    )
open(f, "w").write(t)
print("Parche aplicado en timer_queue.cpp")
PY
