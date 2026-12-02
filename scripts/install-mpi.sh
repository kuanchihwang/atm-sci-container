#!/bin/sh
set -eu
[ -n "${BASH_VERSION:-}" ] && set -o pipefail

SCRIPTS_PATH="$(dirname "$(realpath "${0}")")"
PATCHES_PATH="$(dirname "${SCRIPTS_PATH}")/patches"
MPI_PATH="$(dirname "${SCRIPTS_PATH}")/src/mpi"

. "${SCRIPTS_PATH}/utility-functions.sh"

###
### User options
###

if [ -z "${1:-}" ] || [ -z "${2:-}" ] || [ -z "${3:-}" ]; then
    exit 1
fi

COMPILER="${1}"
MPI="${2}"
GPU="${3}"

INFRASTRUCTURE_PREFIX="${INFRASTRUCTURE_PREFIX:-/opt/hpc/infrastructure}"
MPI_PREFIX="${MPI_PREFIX:-/opt/hpc/compiler/${COMPILER}/${MPI}}"

if [ ! -f "${INFRASTRUCTURE_PREFIX}/.env" ]; then
    exit 1
fi

. "${INFRASTRUCTURE_PREFIX}/.env"

###
### Individual library compilation and installation functions
###

compile_and_install_mpich_4() {
    echo ">>>>> Preparing MPICH"
    extract_archive "${MPI_PATH}/mpich-4.3.2.tar.gz"
    stage_build_directory mpich-4.3.2

    echo ">>>>> Configuring MPICH"
    ../source/configure --help
    CC="${SELECTED_CC}" MPICHLIB_CFLAGS="${SELECTED_CFLAGS}" \
    CXX="${SELECTED_CXX}" MPICHLIB_CXXFLAGS="${SELECTED_CXXFLAGS}" \
    F77="${SELECTED_FC}" MPICHLIB_FFLAGS="${SELECTED_FCFLAGS}" \
    FC="${SELECTED_FC}" MPICHLIB_FCFLAGS="${SELECTED_FCFLAGS}" \
    ../source/configure --disable-static --enable-shared --prefix="${MPI_PREFIX}" \
        --disable-checkpointing \
        --disable-coverage \
        --disable-cxx \
        --disable-debuginfo \
        --disable-doc \
        --disable-g \
        --disable-mpi-abi \
        --disable-mutex-timing \
        --disable-nolocal \
        --disable-qmpi \
        --disable-timing \
        --enable-error-checking="runtime" \
        --enable-fast="avx,ndebug" \
        --enable-fortran --enable-f77 --enable-f90 --enable-f08 \
        --enable-romio \
        --enable-threads="multiple" \
        --with-device="ch4:ofi" --with-libfabric="${INFRASTRUCTURE_PREFIX}/libfabric" \
        --with-hwloc="${HWLOC_PREFIX}" \
        --with-pm="hydra" \
        --with-wrapper-dl-type="none" \
        --with-xpmem
    patch_libtool_to_disable_rpath

    echo ">>>>> Compiling MPICH"
    make_compile

    echo ">>>>> Installing MPICH"
    make_install

    echo ">>>>> MPICH - OK"
    cd -
}

compile_and_install_mpich_5() {
    case "${GPU}" in
        cuda-12)
            set -- "--with-cuda=${GPU_PREFIX}" \
                   "--with-cuda-sm=70,75,80,89"
            ;;
        cuda-13)
            set -- "--with-cuda=${GPU_PREFIX}" \
                   "--with-cuda-sm=75,80,89,90"
            ;;
        none)
            set --
            ;;
        *)
            return 1
            ;;
    esac

    echo ">>>>> Preparing MPICH"
    extract_archive "${MPI_PATH}/mpich-5.0.2.tar.gz"
    stage_build_directory mpich-5.0.2

    echo ">>>>> Configuring MPICH"
    ../source/configure --help
    CC="${SELECTED_CC}" MPICHLIB_CFLAGS="${SELECTED_CFLAGS}" \
    CXX="${SELECTED_CXX}" MPICHLIB_CXXFLAGS="${SELECTED_CXXFLAGS}" \
    F77="${SELECTED_FC}" MPICHLIB_FFLAGS="${SELECTED_FCFLAGS}" \
    FC="${SELECTED_FC}" MPICHLIB_FCFLAGS="${SELECTED_FCFLAGS}" \
    ../source/configure --disable-static --enable-shared --prefix="${MPI_PREFIX}" \
        --disable-checkpointing \
        --disable-coverage \
        --disable-cxx \
        --disable-debuginfo \
        --disable-doc \
        --disable-g \
        --disable-mpi-abi \
        --disable-mutex-timing \
        --disable-nolocal \
        --disable-qmpi \
        --disable-timing \
        --enable-error-checking="runtime" \
        --enable-fast="avx,ndebug" \
        --enable-fortran --enable-f77 --enable-f90 --enable-f08 \
        --enable-romio \
        --enable-threads="multiple" \
        --with-device="ch4:ofi" --with-libfabric="${INFRASTRUCTURE_PREFIX}/libfabric" \
        --with-hwloc="${HWLOC_PREFIX}" \
        --with-pm="hydra" \
        --with-wrapper-dl-type="none" \
        --with-xpmem \
        "${@}"
    patch_libtool_to_disable_rpath

    echo ">>>>> Compiling MPICH"
    make_compile

    echo ">>>>> Installing MPICH"
    make_install

    echo ">>>>> MPICH - OK"
    cd -
}

compile_and_install_open_mpi_4() {
    echo ">>>>> Preparing Open MPI"
    extract_archive "${MPI_PATH}/openmpi-4.1.9a1.tar.gz"
    stage_build_directory openmpi-4.1.9a1

    echo ">>>>> Configuring Open MPI"
    ../source/configure --help
    CC="${SELECTED_CC}" CFLAGS="${SELECTED_CFLAGS}" \
    CXX="${SELECTED_CXX}" CXXFLAGS="${SELECTED_CXXFLAGS}" \
    FC="${SELECTED_FC}" FCFLAGS="${SELECTED_FCFLAGS}" \
    CPPFLAGS="-I${NUMACTL_PREFIX}/include" \
    LDFLAGS="-L${NUMACTL_PREFIX}/lib" \
    ../source/configure --disable-static --enable-shared --prefix="${MPI_PREFIX}" \
        --disable-coverage \
        --disable-debug \
        --disable-heterogeneous \
        --disable-io-romio \
        --disable-mem-debug \
        --disable-mem-profile \
        --disable-memchecker \
        --disable-mpi-java \
        --disable-picky \
        --disable-script-wrapper-compilers \
        --disable-spc \
        --disable-timing \
        --disable-wrapper-rpath \
        --disable-wrapper-runpath \
        --enable-binaries \
        --enable-dlopen \
        --enable-getpwuid \
        --enable-io-ompio \
        --enable-mpi \
        --enable-mpi-fortran="usempif08" \
        --enable-oshmem \
        --enable-oshmem-fortran \
        --enable-pty-support \
        --with-mpi-param-check="runtime" \
        --with-oshmem-param-check \
        --without-devel-headers \
        --without-valgrind \
        --with-cma \
        --with-hwloc="${HWLOC_PREFIX}" \
        --with-libevent="${LIBEVENT_PREFIX}" \
        --with-ofi="${INFRASTRUCTURE_PREFIX}/libfabric" \
        --with-pmi="${INFRASTRUCTURE_PREFIX}/base" \
        --with-pmix="${INFRASTRUCTURE_PREFIX}/base" \
        --with-ucc="${INFRASTRUCTURE_PREFIX}/ucc" \
        --with-ucx="${INFRASTRUCTURE_PREFIX}/ucx" \
        --with-verbs \
        --with-xpmem \
        --with-zlib="${ZLIB_PREFIX}"
    patch_libtool_to_disable_rpath

    echo ">>>>> Compiling Open MPI"
    make_compile

    echo ">>>>> Installing Open MPI"
    make_install

    echo ">>>>> Open MPI - OK"
    cd -
}

compile_and_install_open_mpi_5() {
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

    echo ">>>>> Preparing Open MPI"
    extract_archive "${MPI_PATH}/openmpi-5.0.11.tar.gz"
    stage_build_directory openmpi-5.0.11

    echo ">>>>> Configuring Open MPI"
    ../source/configure --help
    CC="${SELECTED_CC}" CFLAGS="${SELECTED_CFLAGS}" \
    CXX="${SELECTED_CXX}" CXXFLAGS="${SELECTED_CXXFLAGS}" \
    FC="${SELECTED_FC}" FCFLAGS="${SELECTED_FCFLAGS}" \
    CPPFLAGS="-I${NUMACTL_PREFIX}/include" \
    LDFLAGS="-L${NUMACTL_PREFIX}/lib" \
    ../source/configure --disable-static --enable-shared --prefix="${MPI_PREFIX}" \
        --disable-coverage \
        --disable-debug \
        --disable-heterogeneous \
        --disable-io-romio \
        --disable-mem-debug \
        --disable-mem-profile \
        --disable-memchecker \
        --disable-mpi-java \
        --disable-picky \
        --disable-python-bindings \
        --disable-script-wrapper-compilers \
        --disable-spc \
        --disable-sphinx \
        --disable-timing \
        --disable-wrapper-rpath \
        --disable-wrapper-runpath \
        --enable-binaries \
        --enable-dlopen \
        --enable-getpwuid \
        --enable-io-ompio \
        --enable-mpi \
        --enable-mpi-fortran="usempif08" \
        --enable-oshmem \
        --enable-oshmem-fortran \
        --enable-pty-support \
        --with-mpi-param-check="runtime" \
        --with-oshmem-param-check \
        --without-devel-headers \
        --without-tests-examples \
        --without-valgrind \
        --with-cma \
        --with-hwloc="${HWLOC_PREFIX}" \
        --with-libevent="${LIBEVENT_PREFIX}" \
        --with-ofi="${INFRASTRUCTURE_PREFIX}/libfabric" \
        --with-pmix="${INFRASTRUCTURE_PREFIX}/base" \
        --with-prrte="${INFRASTRUCTURE_PREFIX}/base" \
        --with-ucc="${INFRASTRUCTURE_PREFIX}/ucc" \
        --with-ucx="${INFRASTRUCTURE_PREFIX}/ucx" \
        --with-xpmem \
        --with-zlib="${ZLIB_PREFIX}" \
        "${@}"
    patch_libtool_to_disable_rpath

    echo ">>>>> Compiling Open MPI"
    make_compile

    echo ">>>>> Installing Open MPI"
    make_install

    echo ">>>>> Open MPI - OK"
    cd -
}

###
### Main
###

set_selected_compiler "${COMPILER}"

echo "This script builds and installs optimized MPICH / Open MPI."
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
echo "    Install Location: ${MPI_PREFIX}"
echo ""

confirm_to_continue || exit 0
echo ""

case "${MPI}" in
    intel-mpi)
        MPI_PATH="$(dirname "${SCRIPTS_PATH}")/bin/mpi"

        case "${COMPILER}" in
            intel-2024)
                sh "${MPI_PATH}/l_mpi_oneapi_p_2021.13.1.769_offline.sh" \
                    -r yes -a --action install --eula accept --silent
                rm -fr /opt/intel/oneapi/installer
                rm -fr /opt/intel/oneapi/logs
                rm -fr /opt/intel/packagemanager
                find /var/intel -mindepth 1 \
                    "!" -path "/var/intel/installercache" \
                    "!" -path "/var/intel/installercache/packagemanager.db" \
                    -delete
                ;;
            intel-2025)
                sh "${MPI_PATH}/intel-mpi-2021.17.2.94_offline.sh" \
                    -r yes -a --action install --eula accept --silent
                rm -fr /opt/intel/oneapi/installer
                rm -fr /opt/intel/oneapi/logs
                rm -fr /opt/intel/packagemanager
                find /var/intel -mindepth 1 \
                    "!" -path "/var/intel/installercache" \
                    "!" -path "/var/intel/installercache/packagemanager.db" \
                    -delete
                ;;
            *)
                exit 1
                ;;
        esac
        ;;
    mpich-4)
        mkdir -p "$(dirname "${MPI_PREFIX}")"
        compile_and_install_mpich_4

        patch_binary_to_set_rpath "${MPI_PREFIX}/bin/"* ''
        patch_binary_to_set_rpath "${MPI_PREFIX}/lib/"* '$ORIGIN'":${INFRASTRUCTURE_PREFIX}/base/lib"

        remove_documentation_from_directory "${MPI_PREFIX}"
        remove_libtool_archive_from_directory "${MPI_PREFIX}"
        ;;
    mpich-5)
        mkdir -p "$(dirname "${MPI_PREFIX}")"
        compile_and_install_mpich_5

        patch_binary_to_set_rpath "${MPI_PREFIX}/bin/"* ''
        patch_binary_to_set_rpath "${MPI_PREFIX}/lib/"* '$ORIGIN'":${INFRASTRUCTURE_PREFIX}/base/lib"

        remove_documentation_from_directory "${MPI_PREFIX}"
        remove_libtool_archive_from_directory "${MPI_PREFIX}"
        ;;
    open-mpi-4)
        mkdir -p "$(dirname "${MPI_PREFIX}")"
        compile_and_install_open_mpi_4

        patch_binary_to_set_rpath "${MPI_PREFIX}/bin/"* ''
        patch_binary_to_set_rpath "${MPI_PREFIX}/lib/"* '$ORIGIN'":${INFRASTRUCTURE_PREFIX}/base/lib"

        remove_documentation_from_directory "${MPI_PREFIX}"
        remove_libtool_archive_from_directory "${MPI_PREFIX}"
        ;;
    open-mpi-5)
        mkdir -p "$(dirname "${MPI_PREFIX}")"
        compile_and_install_open_mpi_5

        patch_binary_to_set_rpath "${MPI_PREFIX}/bin/"* ''
        patch_binary_to_set_rpath "${MPI_PREFIX}/lib/"* '$ORIGIN'":${INFRASTRUCTURE_PREFIX}/base/lib"

        remove_documentation_from_directory "${MPI_PREFIX}"
        remove_libtool_archive_from_directory "${MPI_PREFIX}"
        ;;
    *)
        exit 1
        ;;
esac

echo ""
echo "SUCCESSFUL COMPLETION!"
