#!/usr/bin/env bash
set -e
git -C out/sdk-android-src checkout -- include/rex/string/numeric.h include/rex/logging/types.h
sed -i '1s/^/#include <chrono>\n/' out/sdk-android-src/include/rex/logging/types.h
python3 - << 'PY'
import re
f = "out/sdk-android-src/include/rex/string/numeric.h"
t = open(f).read()

pattern = r'auto \[p, error\] =\s*std::from_chars\(range\.data\(\),\s*range\.data\(\)\s*\+\s*range\.size\(\),\s*result,\s*std::chars_format::general\);\s*return error == std::errc\(\) && p == range\.data\(\) \+ range\.size\(\);'

replacement = """if constexpr (std::is_floating_point_v<T>) {
    std::string tmp(range.data(), range.size());
    char* endp = nullptr;
    result = static_cast<T>(std::strtod(tmp.c_str(), &endp));
    return endp != tmp.c_str();
  } else {
    auto [p, error] = std::from_chars(range.data(), range.data() + range.size(), result, std::chars_format::general);
    return error == std::errc() && p == range.data() + range.size();
  }"""

t_new, count = re.subn(pattern, replacement, t)
assert count > 0, "No se encontró el patrón from_chars en numeric.h"
open(f, "w").write(t_new)
print(f"Parche aplicado correctamente ({count} coincidencia)")
PY
