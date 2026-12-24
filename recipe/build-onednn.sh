#!/bin/bash

set -exuo pipefail

if [[ "${target_platform}" == "linux-64" ]]; then
  export LDFLAGS="-lrt ${LDFLAGS}"
elif [[ "${target_platform}" == "linux-ppc64le" ]]; then
  export CFLAGS="${CFLAGS//-fno-plt/}"
  export CXXFLAGS="${CXXFLAGS//-fno-plt/}"
fi

mkdir build
pushd build
DNNL_GPU_RUNTIME="NONE"
DPCPP_HOST_COMPILER="DEFAULT"
if [[ "${dnnl_cpu_runtime}" == "tbb" ]]; then
  export TBBROOT=${PREFIX}
  DNNL_CPU_RUNTIME="TBB"
elif [[ "${dnnl_cpu_runtime}" == "omp" ]]; then
  DNNL_CPU_RUNTIME="OMP"
elif [[ "${dnnl_cpu_runtime}" == "threadpool" ]]; then
  DNNL_CPU_RUNTIME="THREADPOOL"
elif [[ "${dnnl_cpu_runtime}" == "dpcpp" ]]; then
  # Use GCC as SYCL host compiler to build with GNU OpenMP runtime
  DNNL_CPU_RUNTIME="OMP"
  DNNL_GPU_RUNTIME="SYCL"
  DPCPP_HOST_COMPILER="${GXX}"
  # Workaround for missing omp.h in conda-forge oneAPI DPC++ Compiler
  # packages.
  mkdir -p omp_include
  ln -s "$(${GXX} -print-file-name=include)/omp.h" omp_include/omp.h
  export CXXFLAGS="${CXXFLAGS} -isystem ${PWD}/omp_include"
fi

cmake ${CMAKE_ARGS} -GNinja \
  -DDNNL_CPU_RUNTIME=${DNNL_CPU_RUNTIME} \
  -DDNNL_GPU_RUNTIME=${DNNL_GPU_RUNTIME} \
  -DDNNL_DPCPP_HOST_COMPILER=${DPCPP_HOST_COMPILER} \
  ..
ninja install
if [[ "${CONDA_BUILD_CROSS_COMPILATION:-0}" != 1 ]]; then
  # GPU tests are skipped due to lack of GPU installed on the test systems
  # Gtests are sufficient to make sure the library is built correctly
  ctest --output-on-failure -E "gpu|benchdnn"
fi
popd
