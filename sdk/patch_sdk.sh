#!/usr/bin/env bash
set -e
git -C out/sdk-android-src checkout -- include/rex/string/numeric.h include/rex/logging/types.h
sed -i '1s/^/#include <chrono>\n/' out/sdk-android-src/include/rex/logging/types.h
python3 - << 'PY'
f = "out/sdk-android-src/include/rex/string/numeric.h"
t = open(f).read()
old = """  auto [p, error] =
      std::from_chars(range.data(), range.data() + range.size(), result,
                      std::chars_format::general);"""
old_single = "auto [p, error] = std::from_chars(range.data(), range.data() + range.size(), result, std::chars_format::general);"

replacement = """  if constexpr (std::is_floating_point_v<T>) {
    std::string tmp(range.data(), range.size());
    char* endp = nullptr;
    result = static_cast<T>(std::strtod(tmp.c_str(), &endp));
    return endp != tmp.c_str();
  } else {
    auto [p, error] = std::from_chars(range.data(), range.data() + range.size(), result, std::chars_format::general);
    return error == std::errc() && p == range.data() + range.size();
  }"""

if old in t:
    t = t.replace(old, replacement, 1)
    # Eliminar el return original que seguía inmediatamente
    t = t.replace("  return error == std::errc() && p == range.data() + range.size();\n", "", 1)
elif old_single in t:
    t = t.replace(old_single, replacement, 1)
    t = t.replace("return error == std::errc() && p == range.data() + range.size();", "", 1)

open(f, "w").write(t)
PY
