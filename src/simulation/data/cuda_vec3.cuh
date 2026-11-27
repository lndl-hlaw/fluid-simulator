#pragma once
#include "cuda_runtime.h"
#include "device_launch_parameters.h"

namespace simulation {

// Non-owning, trivially copyable view over three device arrays.
// This should be passed to kernels.
struct cudaVec3View
{
    float* x;
    float* y;
    float* z;

    __device__ inline float3 get(int index) const
    {
        return make_float3(x[index], y[index], z[index]);
    }
    __device__ inline void set(int index, float3 v) const
    {
        x[index] = v.x;
        y[index] = v.y;
        z[index] = v.z;
    }
    __device__ inline void add(int index, float3 v) const
    {
        x[index] += v.x;
        y[index] += v.y;
        z[index] += v.z;
    }
    __device__ inline void addf(int index, float v) const
    {
        x[index] += v;
        y[index] += v;
        z[index] += v;
    }
    // __device__ inline void atomicAddVec3(int index, float3 v) const
    // {
    //     atomicAdd(&x[index], v.x);
    //     atomicAdd(&y[index], v.y);
    //     atomicAdd(&z[index], v.z);
    // }
};

// Owning RAII wrapper for three device arrays of `n` floats each.
// Host-only: it allocates in the constructor and frees in the destructor.
// Non-copyable, so device memory has exactly one owner.
// Pass `view()` to kernels.
class cudaVec3
{
    float* x = nullptr;
    float* y = nullptr;
    float* z = nullptr;
    int n = 0;

public:
    explicit cudaVec3(int n);
    ~cudaVec3();

    cudaVec3(const cudaVec3&) = delete;
    cudaVec3& operator=(const cudaVec3&) = delete;

    cudaVec3View view() const { return {x, y, z}; }
    int size() const { return n; }

    // Copies `n` floats from each of the three host arrays.
    void copyFromHost(const float* hostX, const float* hostY, const float* hostZ);
    // Sets all components of all elements to 0.
    void setZero();
};
}
