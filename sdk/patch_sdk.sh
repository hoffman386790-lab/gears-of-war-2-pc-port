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

start = t.find("namespace std::chrono {")
end = t.find("} // namespace std::chrono")
assert start != -1 and end != -1, "No se encontró el bloque namespace std::chrono en chrono.h"

end_line = t.find("\n", end)
t = t[:start] + "#if 0 // Disabled clock_time_conversion specializations for libc++\n" + t[start:end_line+1] + "#endif\n" + t[end_line+1:]
open(file_path, "w").write(t)
print("Bloque namespace std::chrono en chrono.h desactivado limpiamente")
PY
