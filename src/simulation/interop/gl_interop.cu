#include "gl_interop.cuh"
#include "cuda_gl_interop.h"
#include "../../utils/cuda_handle_error.cuh"
#include "../../global/constants.hpp"
#include "../../utils/cu_threads_spatial_division.hpp"
#include <stdexcept>
#include <string>

namespace simulation {
namespace {
// get CUDA a pointer to openGL buffer
void* mapResourceAndGetPointer(cudaGraphicsResource_t resource)
{
    void* resourceBuffer = 0;
    size_t numBytes;
    HANDLE_ERROR(cudaGraphicsMapResources(1, &resource, 0));
    HANDLE_ERROR(cudaGraphicsResourceGetMappedPointer((void**)&resourceBuffer, &numBytes, resource));
    return resourceBuffer;
}


__global__ void glInteropMap3Floats(float* devCudaOffsetBuffer, cudaVec3View positions, int count)
{
    int id = blockIdx.x * blockDim.x + threadIdx.x;
    if (id >= count)
        return;

    // Insert any debug position changes here

    devCudaOffsetBuffer[3 *id] = positions.x[id];
    devCudaOffsetBuffer[3 * id + 1] = positions.y[id];
    devCudaOffsetBuffer[3 * id + 2] = positions.z[id];

}
}

glInterop::glInterop(unsigned int meshVBO, int particleCount) : particleCount(particleCount) {
    HANDLE_ERROR(cudaGraphicsGLRegisterBuffer(&particleResource, meshVBO, cudaGraphicsRegisterFlagsNone));

    // Assert particleResource bytes matches required.
    void* ptr = nullptr;
    size_t bytes = 0;
    HANDLE_ERROR(cudaGraphicsMapResources(1, &particleResource, 0));
    HANDLE_ERROR(cudaGraphicsResourceGetMappedPointer(&ptr, &bytes, particleResource));
    HANDLE_ERROR(cudaGraphicsUnmapResources(1, &particleResource, 0));

    const size_t required = size_t(particleCount) * 3 * sizeof(float);
    if (bytes < required) {
      cudaGraphicsUnregisterResource(particleResource);
      throw std::runtime_error("glInterop: VBO has " + std::to_string(bytes) + " bytes, need " + std::to_string(required));
    }
}

glInterop::~glInterop() {
    HANDLE_ERROR(cudaGraphicsUnregisterResource(particleResource));
}


void glInterop::mapPointsOnParticles(const cudaVec3& positions) {

		// get CUDA a pointer to openGL buffer
		float* devCudaOffsetBuffer = (float*)mapResourceAndGetPointer(particleResource);
		
		// translate our CUDA positions into Vertex offsets
        utils::cuThreads mappingThreads(particleCount);
		glInteropMap3Floats << <mappingThreads.blocks, mappingThreads.threadsPerBlock >> > (devCudaOffsetBuffer, positions.view(), particleCount);

        HANDLE_ERROR(cudaGetLastError());

		HANDLE_ERROR(cudaGraphicsUnmapResources(1, &particleResource, 0));
}
}
