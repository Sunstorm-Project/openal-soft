// Backfill C99 math functions into namespace std for openal-soft.
//
// Solaris 7's libstdc++ <cmath> doesn't expose `using ::lround`,
// `using ::log2`, etc. in some include-order configurations on this
// cross toolchain.  libsolcompat provides the underlying C symbols at
// global scope; these `using` declarations bridge them into std::.
//
// Force-included via `-include` from packages/openal-soft/build.sh.
//
// Pulled in only by openal-soft so other packages keep their existing
// libsolcompat cmath path.
#pragma once

#include <cmath>

namespace std {
    // Double overloads (C99 names — libsolcompat declares them).
    using ::cbrt;
    using ::copysign;
    using ::log2;
    using ::lround;
    using ::round;

    // Float overloads — libstdc++'s <cmath> on this target doesn't expose
    // them in std::, so std::round(float) falls through to the double
    // overload, returns double, and breaks `std::min(round(...), float{...})`
    // calls in alc/effects/chorus.cpp. Provide thin inline wrappers that
    // forward to the C99 *f symbols (libsolcompat provides those too).
    inline float cbrt(float x)               { return ::cbrtf(x); }
    inline float copysign(float x, float y)  { return ::copysignf(x, y); }
    inline float log2(float x)               { return ::log2f(x); }
    inline long  lround(float x)             { return ::lroundf(x); }
    inline float round(float x)              { return ::roundf(x); }
}
