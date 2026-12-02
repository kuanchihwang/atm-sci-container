#!/bin/sh
set -eu
[ -n "${BASH_VERSION:-}" ] && set -o pipefail

# Cache packages locally to speed up subsequent container builds.
# This must be coupled with `RUN --mount=type=cache ...` to work.
echo "keepcache=True" >> /etc/dnf/dnf.conf

# Do not install documentation to reduce container size.
echo "tsflags=nodocs" >> /etc/dnf/dnf.conf

dnf makecache
dnf -y update

dnf -y config-manager --set-enabled crb
dnf -y install "https://dl.fedoraproject.org/pub/epel/epel-release-latest-9.noarch.rpm"

dnf makecache
dnf -y install \
    binutils gcc gcc-c++ gcc-gfortran autoconf automake libtool gdb \
    diffstat diffutils git git-lfs make patch patchutils pkgconf pkgconf-pkg-config \
    bash-completion coreutils-common coreutils-single cpio file less perl-interpreter procps-ng psmisc python-unversioned-command python3 python3-pip python3-setuptools python3.13 python3.13-pip python3.13-setuptools tcsh time vim-minimal \
    ca-certificates curl-minimal hostname openssh-clients rsync wget \
    bzip2 gzip lz4 unzip xz zip zstd
dnf -y install \
    bzip2-devel libzstd-devel lz4-devel xz-devel \
    libnl3-devel pciutils \
    numactl-devel \
    libpciaccess-devel ncurses-devel systemd-devel \
    fuse-devel libconfig-devel libuv-devel libyaml-devel lm_sensors-devel \
    json-c-devel libcurl-devel liburing-devel libuuid-devel \
    libevent-devel \
    fuse3-devel libcap-devel \
    libtirpc-devel
# In RHEL 9+, do not modify the system Python, and do not use `alternatives` to manage the unversioned Python.
# https://developers.redhat.com/articles/2025/09/30/how-change-meaning-python-and-python3-rhel
ln -s /usr/bin/python3.13 /usr/local/bin/python
ln -s /usr/bin/python3.13 /usr/local/bin/python3
# In `libtirpc-devel`, `/usr/include/tirpc/rpc/types.h` has `#include <netconfig.h>`, but `netconfig.h`
# is not in the default include path, `/usr/include`. This causes WRF to fail to build.
ln -s tirpc/netconfig.h /usr/include/netconfig.h

# Install newer CMake than the distribution one.
CMAKE_VERSION="3.31.12"
mkdir -p /opt/hpc/core/cmake
wget -nv "https://github.com/Kitware/CMake/releases/download/v${CMAKE_VERSION}/cmake-${CMAKE_VERSION}-linux-x86_64.tar.gz"
wget -nv -O - "https://github.com/Kitware/CMake/releases/download/v${CMAKE_VERSION}/cmake-${CMAKE_VERSION}-SHA-256.txt" | grep -i "cmake-${CMAKE_VERSION}-linux-x86_64.tar.gz" | sha256sum -c
tar -xf "cmake-${CMAKE_VERSION}-linux-x86_64.tar.gz" -C /opt/hpc/core/cmake --no-same-owner --strip-components=1
rm -fr "cmake-${CMAKE_VERSION}-linux-x86_64.tar.gz"
rm -fr /opt/hpc/core/cmake/doc /opt/hpc/core/cmake/man
unset CMAKE_VERSION

# Install newer jq than the distribution one.
JQ_VERSION="1.8.2"
wget -nv -O /usr/local/bin/jq \
    "https://github.com/jqlang/jq/releases/download/jq-${JQ_VERSION}/jq-linux-amd64"
chmod 0755 /usr/local/bin/jq
unset JQ_VERSION

# Install newer yq than the distribution one.
YQ_VERSION="4.53.6"
wget -nv -O /usr/local/bin/yq \
    "https://github.com/mikefarah/yq/releases/download/v${YQ_VERSION}/yq_linux_amd64"
chmod 0755 /usr/local/bin/yq
unset YQ_VERSION
