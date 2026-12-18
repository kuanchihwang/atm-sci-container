#!/bin/sh

export_environment_hpc() {
    # Only the C locale is available in the container.
    export LC_ALL="C.UTF-8"
    # PMIx is built without munge in the container.
    export PMIX_MCA_psec="native"

    case "${MPI}" in
        intel-mpi)
            # No default tuning for Intel MPI. Nothing to do.
            ;;
        mpich-*)
            # Disable GPU support for MPICH to make it work on CPU-only systems by default.
            # Override this by setting `MPIR_CVAR_ENABLE_GPU=1`.
            if [ "${GPU}" != "none" ]; then
                export MPIR_CVAR_ENABLE_GPU="${MPIR_CVAR_ENABLE_GPU:-0}"
            fi
            ;;
        open-mpi-*)
            # Disable GPU support for Open MPI to make it work on CPU-only systems by default.
            # Override this by setting `OMPI_MCA_accelerator=cuda|rocm`.
            if [ "${GPU}" != "none" ]; then
                export OMPI_MCA_accelerator="${OMPI_MCA_accelerator:-null}"
            fi

            # Set the communication library for Open MPI. Default is to let Open MPI auto-detect.
            OMPI_COMM="${OMPI_COMM:-}"

            case "${OMPI_COMM}" in
                ofi)
                    export OMPI_MCA_btl="${OMPI_MCA_btl:-^ofi,uct}"
                    export OMPI_MCA_mtl="${OMPI_MCA_mtl:-ofi}"
                    export OMPI_MCA_pml="${OMPI_MCA_pml:-cm}"
                    ;;
                ucx)
                    export OMPI_MCA_btl="${OMPI_MCA_btl:-^ofi,uct}"
                    export OMPI_MCA_osc="${OMPI_MCA_osc:-ucx}"
                    export OMPI_MCA_pml="${OMPI_MCA_pml:-ucx}"

                    export OMPI_MCA_coll_ucc_enable="${OMPI_MCA_coll_ucc_enable:-1}"
                    export OMPI_MCA_coll_ucc_priority="${OMPI_MCA_coll_ucc_priority:-100}"
                    ;;
                *)
                    # No or unsupported communication library is specified. Nothing to do.
                    ;;
            esac

            unset OMPI_COMM
            ;;
        *)
            return 1
            ;;
    esac

    return 0
}

export_environment_atm_sci() {
    if [ -z "${LIBRARY_PREFIX_COMPILER_SPECIFIC:-}" ] || [ -z "${LIBRARY_PREFIX_MPI_SPECIFIC:-}" ]; then
        return 0
    fi

    if [ ! -d "${LIBRARY_PREFIX_COMPILER_SPECIFIC}" ] || [ ! -d "${LIBRARY_PREFIX_MPI_SPECIFIC}" ]; then
        return 0
    fi

    CONTAINER_PRESET="${CONTAINER_PRESET:-}"

    case "${CONTAINER_PRESET}" in
        cesm)
            CONTAINER_ENVIRONMENT="base+pnetcdf3+phdf5+pnetcdf4+pio+cprnc+lapack+esmf${CONTAINER_ENVIRONMENT:++${CONTAINER_ENVIRONMENT}}"

            export PNETCDF="${LIBRARY_PREFIX_MPI_SPECIFIC}/pnetcdf3"
            export NETCDF="${LIBRARY_PREFIX_MPI_SPECIFIC}/pnetcdf4"
            export PIO="${LIBRARY_PREFIX_MPI_SPECIFIC}/pio"

            # Auto-detect the number of physical cores for CESM through `ccs_config`.
            export CESM_NTASKS_PER_NODE="$(lscpu --online --parse="CORE,SOCKET" | grep -v "^#" | sort -u | wc -l)"
            ;;
        mpas)
            CONTAINER_ENVIRONMENT="base+pnetcdf3+phdf5+pnetcdf4+pio${CONTAINER_ENVIRONMENT:++${CONTAINER_ENVIRONMENT}}"

            export PNETCDF="${LIBRARY_PREFIX_MPI_SPECIFIC}/pnetcdf3"
            export NETCDF="${LIBRARY_PREFIX_MPI_SPECIFIC}/pnetcdf4"
            export PIO="${LIBRARY_PREFIX_MPI_SPECIFIC}/pio"
            ;;
        wrf)
            CONTAINER_ENVIRONMENT="base+hdf5+netcdf4${CONTAINER_ENVIRONMENT:++${CONTAINER_ENVIRONMENT}}"

            export JASPERINC="${LIBRARY_PREFIX_COMPILER_SPECIFIC}/base/include"
            export JASPERLIB="${LIBRARY_PREFIX_COMPILER_SPECIFIC}/base/lib"
            export HDF5="${LIBRARY_PREFIX_COMPILER_SPECIFIC}/hdf5"
            export NETCDF="${LIBRARY_PREFIX_COMPILER_SPECIFIC}/netcdf4"

            export WRFIO_NCD_NO_LARGE_FILE_SUPPORT="0"
            ;;
        *)
            # No or unsupported preset is specified. Nothing to do.
            ;;
    esac

    CONTAINER_ENVIRONMENT="${CONTAINER_ENVIRONMENT:-}"

    while IFS="" read -r x; do
        case "${x}" in
            base)
                export LD_LIBRARY_PATH="${LIBRARY_PREFIX_COMPILER_SPECIFIC}/base/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
                export PATH="${LIBRARY_PREFIX_COMPILER_SPECIFIC}/base/bin${PATH:+:${PATH}}"

                export CMAKE_PREFIX_PATH="${LIBRARY_PREFIX_COMPILER_SPECIFIC}/base${CMAKE_PREFIX_PATH:+:${CMAKE_PREFIX_PATH}}"
                ;;
            hdf5)
                export LD_LIBRARY_PATH="${LIBRARY_PREFIX_COMPILER_SPECIFIC}/hdf5/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
                export PATH="${LIBRARY_PREFIX_COMPILER_SPECIFIC}/hdf5/bin${PATH:+:${PATH}}"
                ;;
            lapack)
                export LD_LIBRARY_PATH="${LIBRARY_PREFIX_COMPILER_SPECIFIC}/lapack/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
                ;;
            netcdf3)
                export LD_LIBRARY_PATH="${LIBRARY_PREFIX_COMPILER_SPECIFIC}/netcdf3/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
                export PATH="${LIBRARY_PREFIX_COMPILER_SPECIFIC}/netcdf3/bin${PATH:+:${PATH}}"

                export CMAKE_PREFIX_PATH="${LIBRARY_PREFIX_COMPILER_SPECIFIC}/netcdf3${CMAKE_PREFIX_PATH:+:${CMAKE_PREFIX_PATH}}"
                ;;
            netcdf4)
                export LD_LIBRARY_PATH="${LIBRARY_PREFIX_COMPILER_SPECIFIC}/netcdf4/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
                export PATH="${LIBRARY_PREFIX_COMPILER_SPECIFIC}/netcdf4/bin${PATH:+:${PATH}}"

                export CMAKE_PREFIX_PATH="${LIBRARY_PREFIX_COMPILER_SPECIFIC}/netcdf4${CMAKE_PREFIX_PATH:+:${CMAKE_PREFIX_PATH}}"
                ;;
            cprnc)
                export PATH="/opt/hpc/core/cprnc/bin${PATH:+:${PATH}}"
                ;;
            esmf)
                export LD_LIBRARY_PATH="$(dirname "$(find "${LIBRARY_PREFIX_MPI_SPECIFIC}/esmf/lib" -name "libesmf.so" -type f -print -quit)")${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
                export PATH="$(dirname "$(find "${LIBRARY_PREFIX_MPI_SPECIFIC}/esmf/bin" -name "ESMF_PrintInfo" -type f -print -quit)")${PATH:+:${PATH}}"

                export CMAKE_PREFIX_PATH="${LIBRARY_PREFIX_MPI_SPECIFIC}/esmf${CMAKE_PREFIX_PATH:+:${CMAKE_PREFIX_PATH}}"
                export ESMFMKFILE="$(find "${LIBRARY_PREFIX_MPI_SPECIFIC}/esmf/lib" -name "esmf.mk" -type f -print -quit)"
                ;;
            pfunit)
                # pFUnit typically requires CMake. Give it hints to find the correct compilers.
                case "${MPI}" in
                    intel-mpi)
                        case "${COMPILER}" in
                            intel-2024)
                                export CC="mpiicx"
                                export CXX="mpiicpx"
                                export FC="mpiifort"
                                ;;
                            intel-2025)
                                export CC="mpiicx"
                                export CXX="mpiicpx"
                                export FC="mpiifx"
                                ;;
                            *)
                                return 1
                                ;;
                        esac
                        ;;
                    mpich-4|mpich-5)
                        export CC="mpicc"
                        export CXX="mpic++"
                        export FC="mpifort"
                        ;;
                    open-mpi-4|open-mpi-5)
                        export CC="mpicc"
                        export CXX="mpic++"
                        export FC="mpifort"
                        ;;
                    *)
                        return 1
                        ;;
                esac

                export CMAKE_PREFIX_PATH="${LIBRARY_PREFIX_MPI_SPECIFIC}/pfunit${CMAKE_PREFIX_PATH:+:${CMAKE_PREFIX_PATH}}"
                ;;
            phdf5)
                export LD_LIBRARY_PATH="${LIBRARY_PREFIX_MPI_SPECIFIC}/phdf5/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
                export PATH="${LIBRARY_PREFIX_MPI_SPECIFIC}/phdf5/bin${PATH:+:${PATH}}"
                ;;
            pio)
                export LD_LIBRARY_PATH="${LIBRARY_PREFIX_MPI_SPECIFIC}/pio/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"

                export CMAKE_PREFIX_PATH="${LIBRARY_PREFIX_MPI_SPECIFIC}/pio${CMAKE_PREFIX_PATH:+:${CMAKE_PREFIX_PATH}}"
                ;;
            pnetcdf3)
                export LD_LIBRARY_PATH="${LIBRARY_PREFIX_MPI_SPECIFIC}/pnetcdf3/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
                export PATH="${LIBRARY_PREFIX_MPI_SPECIFIC}/pnetcdf3/bin${PATH:+:${PATH}}"

                export CMAKE_PREFIX_PATH="${LIBRARY_PREFIX_MPI_SPECIFIC}/pnetcdf3${CMAKE_PREFIX_PATH:+:${CMAKE_PREFIX_PATH}}"
                ;;
            pnetcdf4)
                export LD_LIBRARY_PATH="${LIBRARY_PREFIX_MPI_SPECIFIC}/pnetcdf4/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
                export PATH="${LIBRARY_PREFIX_MPI_SPECIFIC}/pnetcdf4/bin${PATH:+:${PATH}}"

                export CMAKE_PREFIX_PATH="${LIBRARY_PREFIX_MPI_SPECIFIC}/pnetcdf4${CMAKE_PREFIX_PATH:+:${CMAKE_PREFIX_PATH}}"
                ;;
            scotch)
                export LD_LIBRARY_PATH="${LIBRARY_PREFIX_MPI_SPECIFIC}/scotch/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
                export PATH="${LIBRARY_PREFIX_MPI_SPECIFIC}/scotch/bin${PATH:+:${PATH}}"

                export CMAKE_PREFIX_PATH="${LIBRARY_PREFIX_MPI_SPECIFIC}/scotch${CMAKE_PREFIX_PATH:+:${CMAKE_PREFIX_PATH}}"
                ;;
            *)
                # No or unsupported environment is specified. Nothing to do.
                ;;
        esac
    done <<< "$(echo "${CONTAINER_ENVIRONMENT}" | tr "+" "\n")"

    unset x

    unset CONTAINER_PRESET
    unset CONTAINER_ENVIRONMENT

    return 0
}

export_environment_hpc
export_environment_atm_sci
