@echo on

md "%SRC_DIR%"\build
pushd "%SRC_DIR%"\build
set CMAKE_PREFIX_PATH=%LIBRARY_PREFIX%
set DNNL_GPU_RUNTIME=NONE
set DPCPP_HOST_COMPILER=DEFAULT
if [%dnnl_cpu_runtime%]==[tbb] (
    set TBBROOT=%LIBRARY_PREFIX%
    set DNNL_CPU_RUNTIME=TBB
    )
if [%dnnl_cpu_runtime%]==[omp] set DNNL_CPU_RUNTIME=OMP
if [%dnnl_cpu_runtime%]==[threadpool] set DNNL_CPU_RUNTIME=THREADPOOL
if [%dnnl_cpu_runtime%]==[dpcpp] (
    rem Use MSVC as SYCL host compiler to build with MSVC OpenMP runtime
    set DNNL_CPU_RUNTIME=OMP
    set DNNL_GPU_RUNTIME=SYCL
    set DPCPP_HOST_COMPILER=cl
    rem Suppress spurious deprecation warnings from SYCL headers that cause build timeouts
    set "CXXFLAGS=%CXXFLAGS% -Wno-deprecated-declarations"
    )

cmake -GNinja %CMAKE_ARGS% ^
  -DCMAKE_INSTALL_PREFIX=%LIBRARY_PREFIX% ^
  -DDNNL_CPU_RUNTIME=%DNNL_CPU_RUNTIME% ^
  -DDNNL_GPU_RUNTIME=%DNNL_GPU_RUNTIME% ^
  -DDNNL_DPCPP_HOST_COMPILER=%DPCPP_HOST_COMPILER% ^
  ..
if errorlevel 1 exit 1
ninja install
if errorlevel 1 exit 1
rem oneAPI DPC++ Compiler does not see CPU devices unless OpenCL vendor is
rem registered in registry
rem https://github.com/conda-forge/intel-compiler-repack-feedstock/issues/93
if [%DNNL_GPU_RUNTIME%]==[SYCL] if defined CI (
    reg add HKLM\SOFTWARE\Khronos\OpenCL\Vendors /v "%LIBRARY_BIN%\intel-ocl-cpu\intelocl64.dll" /t REG_DWORD /d 0 /f /reg:64
    if errorlevel 1 exit 1
    )
:: GPU tests are skipped due to lack of GPU installed on the test systems
:: Gtests are sufficient to make sure the library is built correctly
ctest --output-on-failure -E "(gpu|benchdnn)"
if errorlevel 1 exit 1
popd
