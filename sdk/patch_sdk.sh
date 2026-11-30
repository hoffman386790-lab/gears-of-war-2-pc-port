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
f = "out/sdk-android-src/include/rex/chrono/chrono.h"
t = open(f).read()

target = "struct clock_time_conversion<::rex::chrono::XSystemClock,\n                               ::rex::chrono::WinSystemClock>"
if target not in t:
    # Buscar la segunda aparición de clock_time_conversion<::rex::chrono::XSystemClock
    first = t.find("clock_time_conversion<::rex::chrono::XSystemClock")
    second = t.find("clock_time_conversion<::rex::chrono::XSystemClock", first + 1)
    if second != -1:
        # Retroceder hasta 'template'
        tmpl = t.rfind("template", 0, second)
        # Avanzar hasta el cierre '};' de ese struct
        end_struct = t.find("};", second)
        if tmpl != -1 and end_struct != -1:
            t = t[:tmpl] + "// Patched duplicate clock_time_conversion for libc++\n" + t[end_struct + 2:]

open(f, "w").write(t)
print("Parche aplicado en chrono.h")
PY
