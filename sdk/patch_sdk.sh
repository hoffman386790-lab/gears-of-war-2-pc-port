#!/usr/bin/env bash
set -e
git -C out/sdk-android-src checkout -- include/rex/string/numeric.h include/rex/logging/types.h
sed -i '1s/^/#include <chrono>\n/' out/sdk-android-src/include/rex/logging/types.h
python3 - << 'PY'
import re
f = "out/sdk-android-src/include/rex/string/numeric.h"
t = open(f).read()

pattern = r'std::from_chars\(\s*range\.data\(\),\s*range\.data\(\)\s*\+\s*range\.size\(\),\s*result,\s*std::chars_format::general\s*\)'

replacement = """([&]() -> std::from_chars_result {
    std::string tmp(range.data(), range.size());
    char* endp = nullptr;
    result = static_cast<T>(std::strtod(tmp.c_str(), &endp));
    if (endp != tmp.c_str()) return {range.data() + (endp - tmp.c_str()), std::errc{}};
    return {range.data(), std::errc::invalid_argument};
  }())"""

t_new, count = re.subn(pattern, replacement, t)
assert count > 0, "No se encontró std::from_chars con chars_format::general"
open(f, "w").write(t_new)
print(f"Parche lambda aplicado ({count} coincidencia)")
PY
