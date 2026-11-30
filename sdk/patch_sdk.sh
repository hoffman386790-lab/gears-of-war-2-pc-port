#!/usr/bin/env bash
set -e
sed -i '1s/^/#include <chrono>\n/' out/sdk-android-src/include/rex/logging/types.h
python3 - << 'PY'
f = "out/sdk-android-src/include/rex/string/numeric.h"
t = open(f).read()
t = t.replace(
    "auto [p, error] = std::from_chars(range.data(), range.data() + range.size(), result,",
    "if constexpr (std::is_floating_point_v<T>) { std::string tmp(range.data(), range.size()); char* endp = nullptr; result = static_cast<T>(std::strtod(tmp.c_str(), &endp)); return endp != tmp.c_str(); } else { auto [p, error] = std::from_chars(range.data(), range.data() + range.size(), result,"
)
open(f, "w").write(t)
PY
