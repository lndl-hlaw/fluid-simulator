#pragma once
#include "cuda_runtime.h"
#include "../../graphics/mesh/mesh.hpp"
#include "../data/cuda_vec3.cuh"

namespace simulation {

class glInterop {
    cudaGraphicsResource_t particleResource;
    int particleCount;
public:
    glInterop(unsigned int meshVBO, int particleCount);
    glInterop(const glInterop&) = delete; 
    glInterop& operator=(const glInterop&) = delete;
    ~glInterop();
    void mapPointsOnParticles(const cudaVec3& positions);
};

}
