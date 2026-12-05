#!/bin/sh
set -eu
[ -n "${BASH_VERSION:-}" ] && set -o pipefail

SCRIPTS_PATH="$(dirname "$(realpath "${0}")")"
PATCHES_PATH="$(dirname "${SCRIPTS_PATH}")/patches"
INFRASTRUCTURE_PATH="$(dirname "${SCRIPTS_PATH}")/src/infrastructure"

. "${SCRIPTS_PATH}/utility-functions.sh"

###
### User options
###

if [ -z "${1:-}" ]; then
    exit 1
fi

GPU="${1}"

INFRASTRUCTURE_PREFIX="${INFRASTRUCTURE_PREFIX:-/opt/hpc/infrastructure}"

HAVE_EXTERNAL_HWLOC="${HAVE_EXTERNAL_HWLOC:-false}"
HAVE_EXTERNAL_LIBCXI="${HAVE_EXTERNAL_LIBCXI:-false}"
HAVE_EXTERNAL_LIBEVENT="${HAVE_EXTERNAL_LIBEVENT:-false}"
HAVE_EXTERNAL_LIBXML2="${HAVE_EXTERNAL_LIBXML2:-false}"
HAVE_EXTERNAL_NUMACTL="${HAVE_EXTERNAL_NUMACTL:-false}"
HAVE_EXTERNAL_ZLIB="${HAVE_EXTERNAL_ZLIB:-false}"

###
### Individual library compilation and installation functions
###

compile_and_install_patchelf() {
    echo ">>>>> Preparing patchelf"
    extract_archive "${INFRASTRUCTURE_PATH}/patchelf-0.19.3.tar.gz"
    stage_build_directory patchelf-0.19.3

    echo ">>>>> Configuring patchelf"
    ../source/configure --help
    CC="${SELECTED_CC}" CFLAGS="${SELECTED_CFLAGS}" \
    CXX="${SELECTED_CXX}" CXXFLAGS="${SELECTED_CXXFLAGS}" \
    ../source/configure --prefix="$(pwd)/patchelf-install"

    echo ">>>>> Compiling patchelf"
    make_compile

    echo ">>>>> Installing patchelf"
    make_install
    cp -af patchelf-install/bin/patchelf /usr/local/bin

    echo ">>>>> patchelf - OK"
    cd -
}

compile_and_install_zlib() {
    case "${HAVE_EXTERNAL_ZLIB}" in
        true)
            ZLIB_PREFIX="${ZLIB_PREFIX:-/usr}"

            return 0
            ;;
        false)
            ;;
        *)
            return 1
            ;;
    esac

    ZLIB_PREFIX="${INFRASTRUCTURE_PREFIX}/base"

    echo ">>>>> Preparing zlib"
    extract_archive "${INFRASTRUCTURE_PATH}/zlib-1.3.2.tar.gz"
    stage_build_directory zlib-1.3.2

    echo ">>>>> Configuring zlib"
    ../source/configure --help
    # There is no way to prevent zlib from building static libraries.
    CC="${SELECTED_CC}" CFLAGS="${SELECTED_CFLAGS}" \
    CXX="${SELECTED_CXX}" CXXFLAGS="${SELECTED_CXXFLAGS}" \
    ../source/configure --shared --prefix="${ZLIB_PREFIX}"

    echo ">>>>> Compiling zlib"
    make_compile

    echo ">>>>> Installing zlib"
    make_install
    # Static libraries are not desired. Delete them afterwards.
    remove_static_library_from_directory "${ZLIB_PREFIX}"

    echo ">>>>> zlib - OK"
    cd -
}

compile_and_install_numactl() {
    case "${HAVE_EXTERNAL_NUMACTL}" in
        true)
            NUMACTL_PREFIX="${NUMACTL_PREFIX:-/usr}"

            return 0
            ;;
        false)
            ;;
        *)
            return 1
            ;;
    esac

    NUMACTL_PREFIX="${INFRASTRUCTURE_PREFIX}/base"

    echo ">>>>> Preparing numactl"
    extract_archive "${INFRASTRUCTURE_PATH}/numactl-2.0.19.tar.gz"
    stage_build_directory numactl-2.0.19

    echo ">>>>> Configuring numactl"
    ../source/configure --help
    CC="${SELECTED_CC}" CFLAGS="${SELECTED_CFLAGS}" \
    CXX="${SELECTED_CXX}" CXXFLAGS="${SELECTED_CXXFLAGS}" \
    ../source/configure --disable-static --enable-shared --prefix="${NUMACTL_PREFIX}"
    patch_libtool_to_disable_rpath

    echo ">>>>> Compiling numactl"
    make_compile

    echo ">>>>> Installing numactl"
    make_install

    echo ">>>>> numactl - OK"
    cd -
}

compile_and_install_libxml2() {
    case "${HAVE_EXTERNAL_LIBXML2}" in
        true)
            LIBXML2_PREFIX="${LIBXML2_PREFIX:-/usr}"

            return 0
            ;;
        false)
            ;;
        *)
            return 1
            ;;
    esac

    LIBXML2_PREFIX="${INFRASTRUCTURE_PREFIX}/base"

    echo ">>>>> Preparing libxml2"
    extract_archive "${INFRASTRUCTURE_PATH}/libxml2-2.13.9.tar.xz"
    stage_build_directory libxml2-2.13.9

    echo ">>>>> Configuring libxml2"
    ../source/configure --help
    CC="${SELECTED_CC}" CFLAGS="${SELECTED_CFLAGS}" \
    CXX="${SELECTED_CXX}" CXXFLAGS="${SELECTED_CXXFLAGS}" \
    ../source/configure --disable-static --enable-shared --prefix="${LIBXML2_PREFIX}" \
        --with-legacy \
        --without-ftp \
        --without-http \
        --without-lzma \
        --without-modules \
        --without-python \
        --without-schematron \
        --without-xptr-locs \
        --without-zlib
    patch_libtool_to_disable_rpath

    echo ">>>>> Compiling libxml2"
    make_compile

    echo ">>>>> Installing libxml2"
    make_install

    echo ">>>>> libxml2 - OK"
    cd -
}

compile_and_install_hwloc() {
    case "${HAVE_EXTERNAL_HWLOC}" in
        true)
            HWLOC_PREFIX="${HWLOC_PREFIX:-/usr}"

            return 0
            ;;
        false)
            ;;
        *)
            return 1
            ;;
    esac

    HWLOC_PREFIX="${INFRASTRUCTURE_PREFIX}/base"

    case "${GPU}" in
        cuda-12|cuda-13)
            set -- "--with-cuda=${GPU_PREFIX}"
            ;;
        none)
            set --
            ;;
        *)
            return 1
            ;;
    esac

    echo ">>>>> Preparing hwloc"
    extract_archive "${INFRASTRUCTURE_PATH}/hwloc-2.12.2.tar.gz"
    stage_build_directory hwloc-2.12.2

    echo ">>>>> Configuring hwloc"
    ../source/configure --help
    CC="${SELECTED_CC}" CFLAGS="${SELECTED_CFLAGS}" \
    CXX="${SELECTED_CXX}" CXXFLAGS="${SELECTED_CXXFLAGS}" \
    CPPFLAGS="-I${LIBXML2_PREFIX}/include/libxml2 -I${NUMACTL_PREFIX}/include" \
    LDFLAGS="-L${LIBXML2_PREFIX}/lib -L${NUMACTL_PREFIX}/lib" \
    PKG_CONFIG_PATH="${LIBXML2_PREFIX}/lib/pkgconfig:${NUMACTL_PREFIX}/lib/pkgconfig" \
    ../source/configure --disable-static --enable-shared --prefix="${HWLOC_PREFIX}" \
        --disable-cairo \
        --disable-debug \
        --disable-doxygen \
        --enable-cpuid \
        --enable-io \
        --enable-libudev \
        --enable-libxml2 \
        --enable-pci \
        --enable-plugin-dlopen \
        --enable-plugins \
        --without-x \
        "${@}"
    patch_libtool_to_disable_rpath

    echo ">>>>> Compiling hwloc"
    make_compile

    echo ">>>>> Installing hwloc"
    make_install

    echo ">>>>> hwloc - OK"
    cd -
}

# The driver binaries of HPE Slingshot 11 NIC are not publicly available.
# However, the source code is, at least for the user space part.
# Compile and install `libcxi` manually.
compile_and_install_libcxi() {
    case "${HAVE_EXTERNAL_LIBCXI}" in
        true)
            LIBCXI_PREFIX="${LIBCXI_PREFIX:-/usr}"

            return 0
            ;;
        false)
            ;;
        *)
            return 1
            ;;
    esac

    LIBCXI_PREFIX="${INFRASTRUCTURE_PREFIX}/libcxi"

    mkdir -p "${LIBCXI_PREFIX}/include"
    mkdir -p "${LIBCXI_PREFIX}/lib"
    mkdir -p "${LIBCXI_PREFIX}/share"

    extract_archive "${INFRASTRUCTURE_PATH}/shs-cassini-headers-12.0.2.tar.gz"
    cp -af shs-cassini-headers-release-shs-12.0.2/include/* "${LIBCXI_PREFIX}/include"
    cp -af shs-cassini-headers-release-shs-12.0.2/share/*   "${LIBCXI_PREFIX}/share"

    extract_archive "${INFRASTRUCTURE_PATH}/shs-cxi-driver-12.0.2.tar.gz"
    cp -af shs-cxi-driver-release-shs-12.0.2/include/*      "${LIBCXI_PREFIX}/include"

    echo ">>>>> Preparing libcxi"
    extract_archive "${INFRASTRUCTURE_PATH}/shs-libcxi-12.0.2.tar.gz"
    apply_patch_to_directory "${PATCHES_PATH}/shs-libcxi-"*".patch" shs-libcxi-release-shs-12.0.2
    cd shs-libcxi-release-shs-12.0.2
    autoreconf -fi

    echo ">>>>> Configuring libcxi"
    ./configure --help
    CC="${SELECTED_CC}" CFLAGS="${SELECTED_CFLAGS}" \
    CXX="${SELECTED_CXX}" CXXFLAGS="${SELECTED_CXXFLAGS}" \
    CPPFLAGS="-I${LIBCXI_PREFIX}/include -I${NUMACTL_PREFIX}/include" \
    LDFLAGS="-L${LIBCXI_PREFIX}/lib -L${NUMACTL_PREFIX}/lib" \
    PKG_CONFIG_PATH="${NUMACTL_PREFIX}/lib/pkgconfig" \
    ./configure --disable-static --enable-shared --prefix="${LIBCXI_PREFIX}" \
        --without-systemdsystemunitdir \
        --without-udevrulesdir
    patch_libtool_to_disable_rpath

    echo ">>>>> Compiling libcxi"
    make_compile

    echo ">>>>> Installing libcxi"
    make_install

    echo ">>>>> libcxi - OK"
    cd -
}

compile_and_install_libevent() {
    case "${HAVE_EXTERNAL_LIBEVENT}" in
        true)
            LIBEVENT_PREFIX="${LIBEVENT_PREFIX:-/usr}"

            return 0
            ;;
        false)
            ;;
        *)
            return 1
            ;;
    esac

    LIBEVENT_PREFIX="${INFRASTRUCTURE_PREFIX}/base"

    echo ">>>>> Preparing libevent"
    extract_archive "${INFRASTRUCTURE_PATH}/libevent-2.1.13-stable.tar.gz"
    stage_build_directory libevent-2.1.13-stable

    echo ">>>>> Configuring libevent"
    ../source/configure --help
    CC="${SELECTED_CC}" CFLAGS="${SELECTED_CFLAGS}" \
    CXX="${SELECTED_CXX}" CXXFLAGS="${SELECTED_CXXFLAGS}" \
    ../source/configure --disable-static --enable-shared --prefix="${LIBEVENT_PREFIX}" \
        --disable-debug-mode \
        --disable-doxygen-doc \
        --disable-libevent-regress \
        --disable-openssl \
        --disable-samples \
        --disable-verbose-debug \
        --enable-clock-gettime \
        --enable-malloc-replacement \
        --enable-thread-support
    patch_libtool_to_disable_rpath

    echo ">>>>> Compiling libevent"
    make_compile

    echo ">>>>> Installing libevent"
    make_install

    echo ">>>>> libevent - OK"
    cd -
}

compile_and_install_pmi2() {
    echo ">>>>> Preparing PMI2"
    extract_archive "${INFRASTRUCTURE_PATH}/slurm-24.11.7.tar.bz2"
    stage_build_directory slurm-24.11.7

    echo ">>>>> Configuring PMI2"
    ../source/configure --help
    CC="${SELECTED_CC}" CFLAGS="${SELECTED_CFLAGS}" \
    CXX="${SELECTED_CXX}" CXXFLAGS="${SELECTED_CXXFLAGS}" \
    ../source/configure --disable-static --enable-shared --prefix="${INFRASTRUCTURE_PREFIX}/base" \
        --disable-debug \
        --disable-developer \
        --disable-memory-leak-debug \
        --enable-optimizations \
        --without-munge
    patch_libtool_to_disable_rpath

    echo ">>>>> Compiling PMI2"
    make_compile -C contribs/pmi2

    echo ">>>>> Installing PMI2"
    make_install -C contribs/pmi2

    echo ">>>>> PMI2 - OK"
    cd -
}

compile_and_install_pmix() {
    echo ">>>>> Preparing PMIx"
    extract_archive "${INFRASTRUCTURE_PATH}/pmix-5.0.11.tar.gz"
    apply_patch_to_directory "${PATCHES_PATH}/pmix-"*".patch" pmix-5.0.11
    stage_build_directory pmix-5.0.11

    echo ">>>>> Configuring PMIx"
    ../source/configure --help
    CC="${SELECTED_CC}" CFLAGS="${SELECTED_CFLAGS}" \
    CXX="${SELECTED_CXX}" CXXFLAGS="${SELECTED_CXXFLAGS}" \
    ../source/configure --disable-static --enable-shared --prefix="${INFRASTRUCTURE_PREFIX}/base" \
        --disable-debug \
        --disable-devel-check \
        --disable-memory-sanitizers \
        --disable-pmix-timing \
        --disable-python-bindings \
        --disable-sphinx \
        --disable-wrapper-rpath \
        --disable-wrapper-runpath \
        --enable-dlopen \
        --enable-pmix-binaries \
        --enable-pmix-dlopen \
        --enable-pty-support \
        --with-hwloc="${HWLOC_PREFIX}" \
        --with-libevent="${LIBEVENT_PREFIX}" \
        --with-pmix-headers \
        --with-zlib="${ZLIB_PREFIX}" \
        --without-munge \
        --without-tests-examples
    patch_libtool_to_disable_rpath

    echo ">>>>> Compiling PMIx"
    make_compile

    echo ">>>>> Installing PMIx"
    make_install
    echo "" >> "${INFRASTRUCTURE_PREFIX}/base/etc/pmix-mca-params.conf"
    echo "psec = native" >> "${INFRASTRUCTURE_PREFIX}/base/etc/pmix-mca-params.conf"

    echo ">>>>> PMIx - OK"
    cd -
}

compile_and_install_prrte() {
    echo ">>>>> Preparing PRRTE"
    extract_archive "${INFRASTRUCTURE_PATH}/prrte-3.0.14.tar.gz"
    stage_build_directory prrte-3.0.14

    echo ">>>>> Configuring PRRTE"
    ../source/configure --help
    prepend_ld_library_path "${INFRASTRUCTURE_PREFIX}/base/lib"
    CC="${SELECTED_CC}" CFLAGS="${SELECTED_CFLAGS}" \
    CXX="${SELECTED_CXX}" CXXFLAGS="${SELECTED_CXXFLAGS}" \
    ../source/configure --disable-static --enable-shared --prefix="${INFRASTRUCTURE_PREFIX}/base" \
        --disable-debug \
        --disable-devel-check \
        --disable-memory-sanitizers \
        --disable-sphinx \
        --enable-dlopen \
        --enable-getpwuid \
        --enable-ompi-support \
        --enable-prte-dlopen \
        --enable-pty-support \
        --with-hwloc="${HWLOC_PREFIX}" \
        --with-libevent="${LIBEVENT_PREFIX}" \
        --with-pbs \
        --with-pmix="${INFRASTRUCTURE_PREFIX}/base" \
        --with-slurm \
        --without-devel-headers
    patch_libtool_to_disable_rpath

    echo ">>>>> Compiling PRRTE"
    make_compile

    echo ">>>>> Installing PRRTE"
    make_install

    restore_ld_library_path

    echo ">>>>> PRRTE - OK"
    cd -
}

compile_and_install_ucx() {
    case "${GPU}" in
        cuda-12)
            set -- "--with-cuda=${GPU_PREFIX}" \
                   "--with-nvcc-gencode=-gencode=arch=compute_70,code=sm_70 -gencode=arch=compute_75,code=sm_75 -gencode=arch=compute_80,code=sm_80 -gencode=arch=compute_89,code=sm_89 -gencode=arch=compute_89,code=compute_89"
            ;;
        cuda-13)
            set -- "--with-cuda=${GPU_PREFIX}" \
                   "--with-nvcc-gencode=-gencode=arch=compute_75,code=sm_75 -gencode=arch=compute_80,code=sm_80 -gencode=arch=compute_89,code=sm_89 -gencode=arch=compute_90,code=sm_90 -gencode=arch=compute_90,code=compute_90"
            ;;
        none)
            set --
            ;;
        *)
            return 1
            ;;
    esac

    echo ">>>>> Preparing UCX"
    extract_archive "${INFRASTRUCTURE_PATH}/ucx-1.22.0.tar.gz"
    stage_build_directory ucx-1.22.0

    echo ">>>>> Configuring UCX"
    ../source/contrib/configure-release-mt --help
    # `contrib/configure-release-mt` already sets:
    # --disable-assertions
    # --disable-debug
    # --disable-logging
    # --disable-params-check
    # --enable-mt
    CC="${SELECTED_CC}" CFLAGS="${SELECTED_CFLAGS}" \
    CXX="${SELECTED_CXX}" CXXFLAGS="${SELECTED_CXXFLAGS}" \
    ../source/contrib/configure-release-mt --disable-static --enable-shared --prefix="${INFRASTRUCTURE_PREFIX}/ucx" \
        --disable-debug-data \
        --disable-devel-headers \
        --disable-doxygen-doc \
        --disable-examples \
        --disable-experimental-api \
        --disable-frame-pointer \
        --disable-gcov \
        --disable-gtest \
        --disable-lcov \
        --disable-profiling \
        --disable-stats \
        --disable-test-apps \
        --disable-tuning \
        --enable-cma \
        --enable-compiler-opt \
        --enable-optimizations \
        --with-avx \
        --with-efa \
        --with-fuse3 \
        --with-knem="$(find /opt -maxdepth 1 -iname "knem-*" -print | LC_ALL=C sort | tail -n 1)" \
        --with-mad \
        --with-mlx5 \
        --with-rdmacm \
        --with-verbs \
        --with-xpmem \
        --without-go \
        --without-java \
        --without-valgrind \
        "${@}"
    patch_libtool_to_disable_rpath

    echo ">>>>> Compiling UCX"
    make_compile

    echo ">>>>> Installing UCX"
    make_install

    echo ">>>>> UCX - OK"
    cd -
}

compile_and_install_ucc() {
    case "${GPU}" in
        cuda-12)
            set -- "--with-cuda=${GPU_PREFIX}" \
                   "--with-nvcc-gencode=-gencode=arch=compute_70,code=sm_70 -gencode=arch=compute_75,code=sm_75 -gencode=arch=compute_80,code=sm_80 -gencode=arch=compute_89,code=sm_89 -gencode=arch=compute_89,code=compute_89"
            ;;
        cuda-13)
            set -- "--with-cuda=${GPU_PREFIX}" \
                   "--with-nvcc-gencode=-gencode=arch=compute_75,code=sm_75 -gencode=arch=compute_80,code=sm_80 -gencode=arch=compute_89,code=sm_89 -gencode=arch=compute_90,code=sm_90 -gencode=arch=compute_90,code=compute_90"
            ;;
        none)
            set --
            ;;
        *)
            return 1
            ;;
    esac

    echo ">>>>> Preparing UCC"
    extract_archive "${INFRASTRUCTURE_PATH}/ucc-1.9.0.tar.gz"
    cd ucc-1.9.0
    ./autogen.sh
    cd -
    stage_build_directory ucc-1.9.0

    echo ">>>>> Configuring UCC"
    ../source/configure --help
    prepend_ld_library_path "${INFRASTRUCTURE_PREFIX}/ucx/lib"
    CC="${SELECTED_CC}" CFLAGS="${SELECTED_CFLAGS}" \
    CXX="${SELECTED_CXX}" CXXFLAGS="${SELECTED_CXXFLAGS}" \
    CPPFLAGS="-I${ZLIB_PREFIX}/include" \
    LDFLAGS="-L${ZLIB_PREFIX}/lib" \
    ../source/configure --disable-static --enable-shared --prefix="${INFRASTRUCTURE_PREFIX}/ucc" \
        --disable-assert \
        --disable-debug \
        --disable-doxygen-doc \
        --disable-frame-pointer \
        --disable-gtest \
        --disable-profiling \
        --enable-optimizations \
        --with-avx \
        --with-ibverbs \
        --with-rdmacm \
        --with-sharp="/opt/mellanox/sharp" \
        --with-tls="all" \
        --with-ucx="${INFRASTRUCTURE_PREFIX}/ucx" \
        --without-profiling \
        --without-valgrind \
        "${@}"
    patch_libtool_to_disable_rpath

    echo ">>>>> Compiling UCC"
    make_compile

    echo ">>>>> Installing UCC"
    make_install

    restore_ld_library_path

    echo ">>>>> UCC - OK"
    cd -
}

compile_and_install_libfabric() {
    case "${GPU}" in
        cuda-12|cuda-13)
            set -- "--enable-cuda-dlopen" "--with-cuda=${GPU_PREFIX}"
            ;;
        none)
            set --
            ;;
        *)
            return 1
            ;;
    esac

    echo ">>>>> Preparing libfabric"
    extract_archive "${INFRASTRUCTURE_PATH}/libfabric-2.7.0.tar.bz2"
    stage_build_directory libfabric-2.7.0

    echo ">>>>> Configuring libfabric"
    ../source/configure --help
    # The CXI provider requires `--enable-static` to build successfully.
    CC="${SELECTED_CC}" CFLAGS="${SELECTED_CFLAGS}" \
    CXX="${SELECTED_CXX}" CXXFLAGS="${SELECTED_CXXFLAGS}" \
    CPPFLAGS="-I${LIBCXI_PREFIX}/include -I${HWLOC_PREFIX}/include -I${NUMACTL_PREFIX}/include" \
    LDFLAGS="-L${LIBCXI_PREFIX}/lib -L${HWLOC_PREFIX}/lib -L${NUMACTL_PREFIX}/lib" \
    ../source/configure --enable-static --enable-shared --prefix="${INFRASTRUCTURE_PREFIX}/libfabric" \
        --disable-coverage \
        --disable-debug \
        --disable-direct \
        --disable-monitor \
        --disable-only \
        --disable-perf \
        --disable-profile \
        --disable-trace \
        --disable-ucx \
        --enable-atomics \
        --enable-memhooks-monitor \
        --enable-restricted-dl \
        --enable-uffd-monitor \
        --enable-xpmem \
        --with-default-monitor="uffd" \
        --with-dlopen \
        --with-numa="${NUMACTL_PREFIX}" \
        --with-uring \
        --without-valgrind \
        --enable-cxi="${LIBCXI_PREFIX}" \
        --enable-dmabuf_peer_mem \
        --enable-efa \
        --enable-hook_debug \
        --enable-hook_hmem \
        --enable-lnx \
        --enable-lpp \
        --enable-mrail \
        --enable-opx \
        --enable-psm2 \
        --enable-psm3 \
        --enable-rxd \
        --enable-rxm \
        --enable-shm \
        --enable-sm2 \
        --enable-sockets \
        --enable-tcp \
        --enable-udp \
        --enable-usnic \
        --enable-verbs \
        "${@}"
    patch_libtool_to_disable_rpath

    echo ">>>>> Compiling libfabric"
    make_compile

    echo ">>>>> Installing libfabric"
    make_install
    # Static libraries are not desired. Delete them afterwards.
    remove_static_library_from_directory "${INFRASTRUCTURE_PREFIX}/libfabric"

    echo ">>>>> libfabric - OK"
    cd -
}

###
### Main
###

set_selected_compiler "gnu-11"

echo "This script builds and installs the infrastructure for optimized MPICH / Open MPI."
echo "It is assumed that all prerequisites have already been installed."
echo ""
echo "    C Compiler: ${SELECTED_CC} ($(command -v "${SELECTED_CC}"))"
echo "    C Compiler Flags: ${SELECTED_CFLAGS}"
echo ""
echo "    C++ Compiler: ${SELECTED_CXX} ($(command -v "${SELECTED_CXX}"))"
echo "    C++ Compiler Flags: ${SELECTED_CXXFLAGS}"
echo ""
echo "    Fortran Compiler: ${SELECTED_FC} ($(command -v "${SELECTED_FC}"))"
echo "    Fortran Compiler Flags: ${SELECTED_FCFLAGS}"
echo ""
echo "    Install Location: ${INFRASTRUCTURE_PREFIX}"
echo ""

confirm_to_continue || exit 0
echo ""

mkdir -p "${INFRASTRUCTURE_PREFIX}"

compile_and_install_patchelf

compile_and_install_zlib
echo "ZLIB_PREFIX=${ZLIB_PREFIX}" >> "${INFRASTRUCTURE_PREFIX}/.env"
compile_and_install_numactl
echo "NUMACTL_PREFIX=${NUMACTL_PREFIX}" >> "${INFRASTRUCTURE_PREFIX}/.env"
compile_and_install_libxml2
echo "LIBXML2_PREFIX=${LIBXML2_PREFIX}" >> "${INFRASTRUCTURE_PREFIX}/.env"
compile_and_install_hwloc
echo "HWLOC_PREFIX=${HWLOC_PREFIX}" >> "${INFRASTRUCTURE_PREFIX}/.env"
compile_and_install_libcxi
echo "LIBCXI_PREFIX=${LIBCXI_PREFIX}" >> "${INFRASTRUCTURE_PREFIX}/.env"
compile_and_install_libevent
echo "LIBEVENT_PREFIX=${LIBEVENT_PREFIX}" >> "${INFRASTRUCTURE_PREFIX}/.env"

compile_and_install_pmi2
compile_and_install_pmix
compile_and_install_prrte
compile_and_install_ucx
compile_and_install_ucc
compile_and_install_libfabric

patch_binary_to_set_rpath "${INFRASTRUCTURE_PREFIX}/base/bin/"* ''
patch_binary_to_set_rpath "${INFRASTRUCTURE_PREFIX}/base/lib/"* '$ORIGIN'
patch_binary_to_set_rpath "${INFRASTRUCTURE_PREFIX}/libcxi/bin/"* ''
patch_binary_to_set_rpath "${INFRASTRUCTURE_PREFIX}/libcxi/lib/"* '$ORIGIN'":${INFRASTRUCTURE_PREFIX}/base/lib"
patch_binary_to_set_rpath "${INFRASTRUCTURE_PREFIX}/ucx/bin/"* ''
patch_binary_to_set_rpath "${INFRASTRUCTURE_PREFIX}/ucx/lib/"* '$ORIGIN'":${INFRASTRUCTURE_PREFIX}/base/lib"
patch_binary_to_set_rpath "${INFRASTRUCTURE_PREFIX}/ucc/bin/"* ''
patch_binary_to_set_rpath "${INFRASTRUCTURE_PREFIX}/ucc/lib/"* '$ORIGIN'":${INFRASTRUCTURE_PREFIX}/base/lib"
patch_binary_to_set_rpath "${INFRASTRUCTURE_PREFIX}/libfabric/bin/"* ''
patch_binary_to_set_rpath "${INFRASTRUCTURE_PREFIX}/libfabric/lib/"* '$ORIGIN'":${INFRASTRUCTURE_PREFIX}/base/lib"

remove_documentation_from_directory "${INFRASTRUCTURE_PREFIX}/"*
remove_libtool_archive_from_directory "${INFRASTRUCTURE_PREFIX}/"*
remove_package_config_from_directory "${INFRASTRUCTURE_PREFIX}/"*

echo ""
echo "SUCCESSFUL COMPLETION!"
