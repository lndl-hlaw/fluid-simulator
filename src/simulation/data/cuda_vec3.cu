#include "cuda_vec3.cuh"
#include "../../utils/cuda_handle_error.cuh"

namespace simulation {

cudaVec3::cudaVec3(int n) : n(n)
{
    HANDLE_ERROR(cudaMalloc((void**)&x, n * sizeof(float)));
    HANDLE_ERROR(cudaMalloc((void**)&y, n * sizeof(float)));
    HANDLE_ERROR(cudaMalloc((void**)&z, n * sizeof(float)));
}

cudaVec3::~cudaVec3()
{
    HANDLE_ERROR(cudaFree(x));
    HANDLE_ERROR(cudaFree(y));
    HANDLE_ERROR(cudaFree(z));
}

void cudaVec3::copyFromHost(const float* hostX, const float* hostY, const float* hostZ)
{
    HANDLE_ERROR(cudaMemcpy(x, hostX, n * sizeof(float), cudaMemcpyHostToDevice));
    HANDLE_ERROR(cudaMemcpy(y, hostY, n * sizeof(float), cudaMemcpyHostToDevice));
    HANDLE_ERROR(cudaMemcpy(z, hostZ, n * sizeof(float), cudaMemcpyHostToDevice));
}

void cudaVec3::setZero()
{
    HANDLE_ERROR(cudaMemset(x, 0, n * sizeof(float)));
    HANDLE_ERROR(cudaMemset(y, 0, n * sizeof(float)));
    HANDLE_ERROR(cudaMemset(z, 0, n * sizeof(float)));
}
}
