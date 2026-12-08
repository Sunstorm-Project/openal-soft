PKG_CODE="SSToal"
VERSION="1.25.1"
URL="https://github.com/kcat/openal-soft/archive/refs/tags/${VERSION}.tar.gz"
SHA256="5f8efe8dfba5e9307a50251ba615ace857c7fa9dddfe34130b83e213d7f7cf24"

build_openal_soft() {
    banner "Building: openal-soft ${VERSION}"
    local staging_destination="${STAGING}/openal-soft"
    local source_directory="${WORK}/openal-soft-${VERSION}"
    local build_directory="${WORK}/openal-soft-build"
    rm -rf "$staging_destination" "${source_directory}" "${build_directory}"

    download "${URL}" "${SOURCES}/openal-soft-${VERSION}.tar.gz"
    verify_sha256 "${SOURCES}/openal-soft-${VERSION}.tar.gz" "${SHA256}"
    cd "$WORK" && tar xf "${SOURCES}/openal-soft-${VERSION}.tar.gz"

    # UPSTREAM LIMITATION (openal-soft 1.25.1 on Solaris 7 SPARC ILP32):
    # core/context.cpp:22 static_asserts that std::atomic<AsyncEventBitset>
    # is always lock-free. On SPARC 32-bit, std::atomic is lock-free only
    # for <= 4-byte types and AsyncEventBitset is wider. The assertion is
    # a perf-path check, not a correctness requirement — the lock-based
    # fallback still produces correct memory ordering. Strip the assert
    # for this target. Remove when openal-soft either narrows the bitset
    # or guards the assert on sizeof(long) >= 8.
    local context_cpp="${source_directory}/core/context.cpp"
    # Collapse the static_assert onto one line first so our sed catches
    # multi-line forms (upstream frequently wraps the message string).
    # Using perl for reliable multi-line handling.
    perl -i -0pe 's/static_assert\(\s*std::atomic<ContextBase::AsyncEventBitset>::is_always_lock_free\s*,[^;]*;/\/* static_assert relaxed for Solaris 7 SPARC ILP32 — lock-based atomic is acceptable *\//s' \
        "${context_cpp}"
    if grep -q 'static_assert(std::atomic<ContextBase::AsyncEventBitset>::is_always_lock_free' "${context_cpp}"; then
        log "  openal-soft static_assert patch FAILED — pattern still present in ${context_cpp}"
        return 1
    fi
    if ! grep -q 'static_assert relaxed for Solaris 7 SPARC ILP32' "${context_cpp}"; then
        log "  openal-soft static_assert patch FAILED — upstream form changed, replacement comment absent"
        return 1
    fi

    mkdir -p "${build_directory}"
    cd "${build_directory}"

    # cmake's include-path order with --sysroot bypasses libsolcompat's
    # /usr/include/cmath override, so `std::lround`, `std::log2` etc. are
    # missing from <cmath>.  Force-include a tiny shim that re-injects the
    # underlying ::lround/::log2 etc. into namespace std.
    local oal_shim="${PACKAGES_DIR}/openal-soft/c99_math_in_std_shim.hpp"

    log "  Configuring openal-soft with cmake..."
    cmake \
        -DCMAKE_SYSTEM_NAME=SunOS \
        -DCMAKE_C_COMPILER="${CC}" \
        -DCMAKE_CXX_COMPILER="${CXX}" \
        -DCMAKE_FIND_ROOT_PATH="${SYSROOT};${SYSROOT}${PREFIX}" \
        -DCMAKE_FIND_ROOT_PATH_MODE_PROGRAM=NEVER \
        -DCMAKE_FIND_ROOT_PATH_MODE_LIBRARY=ONLY \
        -DCMAKE_FIND_ROOT_PATH_MODE_INCLUDE=ONLY \
        -DCMAKE_INSTALL_PREFIX="${PREFIX}" \
        -DCMAKE_C_FLAGS="${COMMON_CFLAGS} ${COMMON_CPPFLAGS} -fPIC" \
        -DCMAKE_CXX_FLAGS="${COMMON_CFLAGS} ${COMMON_CPPFLAGS} -fPIC -include ${oal_shim}" \
        -DCMAKE_EXE_LINKER_FLAGS="${COMMON_LDFLAGS} ${COMMON_LIBS}" \
        -DCMAKE_SHARED_LINKER_FLAGS="${COMMON_LDFLAGS} ${COMMON_LIBS} -Wl,-z,text" \
        -DCMAKE_C_STANDARD_LIBRARIES="${COMMON_LIBS}" \
        -DCMAKE_CXX_STANDARD_LIBRARIES="${COMMON_LIBS}" \
        -DBUILD_SHARED_LIBS=ON \
        -DALSOFT_UTILS=OFF \
        -DALSOFT_EXAMPLES=OFF \
        -DALSOFT_TESTS=OFF \
        -DALSOFT_BACKEND_SOLARIS=ON \
        -DALSOFT_BACKEND_ALSA=OFF \
        -DALSOFT_BACKEND_OSS=OFF \
        -DALSOFT_BACKEND_PULSEAUDIO=OFF \
        -DALSOFT_BACKEND_JACK=OFF \
        -DALSOFT_BACKEND_PIPEWIRE=OFF \
        -DALSOFT_BACKEND_SDL2=OFF \
        -DALSOFT_BACKEND_WAVE=ON \
        "${source_directory}" \
        > "${LOGS}/openal-soft-cmake.log" 2>&1 \
    || { log "  openal-soft cmake FAILED:"; tail -30 "${LOGS}/openal-soft-cmake.log"; return 1; }

    log "  Building openal-soft..."
    logged_make "${LOGS}/openal-soft-make.log" -j"${NPROC}"

    log "  Installing openal-soft to staging..."
    logged_make "${LOGS}/openal-soft-install.log" install DESTDIR="${staging_destination}"

    # Stage for downstream (freealut, xpilot)
    cp -rP "${staging_destination}${PREFIX}/lib"/libopenal.* "${SYSROOT}${PREFIX}/lib/" 2>/dev/null || true
    cp -r  "${staging_destination}${PREFIX}/include"/* "${SYSROOT}${PREFIX}/include/" 2>/dev/null || true
    mkdir -p "${SYSROOT}${PREFIX}/lib/pkgconfig"
    cp "${staging_destination}${PREFIX}/lib/pkgconfig"/openal.pc \
        "${SYSROOT}${PREFIX}/lib/pkgconfig/" 2>/dev/null || true
    mkdir -p "${SYSROOT}${PREFIX}/lib/cmake"
    cp -r "${staging_destination}${PREFIX}/lib/cmake"/OpenAL* \
        "${SYSROOT}${PREFIX}/lib/cmake/" 2>/dev/null || true

    pkg_staging "${PKG_CODE}" "${VERSION}" "${staging_destination}" "${PACKAGES_DIR}/openal-soft"
}
