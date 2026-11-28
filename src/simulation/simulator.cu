#include "simulator.cuh"
#include <cuda_runtime_api.h>
#include <vector>
#include <algorithm>
#include <stdexcept>
#include "../global/constants.hpp"
#include "../utils/cu_threads_spatial_division.hpp"
#include "../utils/cuda_handle_error.cuh"
#include "../utils/math.cuh"
#include "data/cuda_vec3.cuh"

namespace simulation {
namespace {

void __global__ propagateVelocities(cudaVec3View positions, cudaVec3View velocities, cudaVec3View accelerations) {
    int id = blockIdx.x * blockDim.x + threadIdx.x;
    if (id >= PARTICLES_COUNT)
        return;
    float3 prevPosition = positions.get(id);
    float3 acceleration = accelerations.get(id);
    float3 velocity = velocities.get(id) + TIME_STEP*acceleration;
    float3 dP = TIME_STEP*velocity;
    float3 newPosition = prevPosition + dP;

    if (newPosition.x <= XMIN) {
        newPosition.x = XMIN + EPSILON;
        velocity.x *= -1*VELOCITY_COLLISION_DAMPING;
    }

    if (newPosition.x >= XMAX) {
        newPosition.x = XMAX - EPSILON;
        velocity.x *= -1*VELOCITY_COLLISION_DAMPING;
    }

    if (newPosition.y <= YMIN) {
        newPosition.y = YMIN + EPSILON;
        velocity.y *= -1*VELOCITY_COLLISION_DAMPING;
    }

    if (newPosition.y >= YMAX) {
        newPosition.y = YMAX - EPSILON;
        velocity.y *= -1*VELOCITY_COLLISION_DAMPING;
    }

    if (newPosition.z <= ZMIN) {
        newPosition.z = ZMIN + EPSILON;
        velocity.z *= -1*VELOCITY_COLLISION_DAMPING;
    }

    if (newPosition.z >= ZMAX) {
        newPosition.z = ZMAX - EPSILON;
        velocity.z *= -1*VELOCITY_COLLISION_DAMPING;
    }

    positions.set(id, newPosition);
    velocities.set(id, velocity);
}

// Kernel K(r) = || (r_0 - r)^2 || 
__device__ float smoothingKernel(float distance) {
    if (distance >= NEIGH_RADIUS) {
        return .0f;
    }

    float radiusDistSquared = (NEIGH_RADIUS - distance)*(NEIGH_RADIUS - distance);
    return radiusDistSquared * SMOOTHING_KERNEL_COEFF;
}

__device__ float smoothingKernelDerivative(float distance) {
    if (distance >= NEIGH_RADIUS) {
        return .0f;
    }
    float radiusDist = (NEIGH_RADIUS - distance);
    return radiusDist * SMOOTHING_KERNEL_DERIV_COEFF;
}

__device__ float viscosityLaplacian(float r) {
    return r < NEIGH_RADIUS ? VISC_LAPLACIAN_COEFF*(NEIGH_RADIUS - r) : .0f;
}

// __device__ float smoothingKernel(float distance, float NEIGH_RADIUS) {
//     if (distance >= NEIGH_RADIUS) {
//         return 0.0f;
//     }
//     
//     // Using standard cubic spline kernel for better stability
//     float q = distance / NEIGH_RADIUS;
//     float factor = 8.0f / (PI * pow(NEIGH_RADIUS, 3.0f));
//     
//     if (q <= 0.5f) {
//         return factor * (6.0f * (pow(q, 3.0f) - pow(q, 2.0f)) + 1.0f);
//     } else {
//         return factor * 2.0f * pow(1.0f - q, 3.0f);
//     }
// }
//
// __device__ float smoothingKernelDerivative(float distance, float NEIGH_RADIUS) {
//     if (distance >= NEIGH_RADIUS || distance < EPSILON) {
//         return .0f;
//     }
//     
//     // Gradient of cubic spline kernel
//     float q = distance / NEIGH_RADIUS;
//     float factor = 48.0f / (PI * pow(NEIGH_RADIUS, 4.0f));
//     float gradient_magnitude;
//     
//     if (q <= 0.5f) {
//         gradient_magnitude = factor * (3.0f * q * q - 2.0f * q);
//     } else {
//         gradient_magnitude = factor * -pow(1.0f - q, 2.0f);
//     }
//     
//     // Return gradient vector (points away from center)
//     return (gradient_magnitude / distance);
// }
void __global__ calculateDensities(cudaVec3View positions, float* densities) {
    int id = blockIdx.x * blockDim.x + threadIdx.x;
    if (id >= PARTICLES_COUNT)
        return;

    float3 myPos = positions.get(id);
    float density = 0.0f;
    for (int i = 0; i < PARTICLES_COUNT ; ++i) {
        if (i == id) {
            density += smoothingKernel(.0f);
        } else {
            float distanceSq = length_squared(positions.get(i) - myPos);
            if (distanceSq < NEIGH_RADIUS_SQUARED) {
                float distance = sqrtf(distanceSq);
                density += smoothingKernel(distance); 
            }
        }
    }
    densities[id] = density;
}

void __global__ calculatePressureForces(cudaVec3View positions, cudaVec3View velocities, cudaVec3View accelerations, float* densities, simParams params) {
    int id = blockIdx.x * blockDim.x + threadIdx.x;
    if (id >= PARTICLES_COUNT)
        return;

    float pressure = 0.0f;
    float3 myPos = positions.get(id);
    float3 pressureForce = make_float3(.0f, .0f, .0f);
    float densityA = densities[id];
    float pressureA = params.stiffness*max(.0f, densityA - params.restDensity);

    float3 myVel = velocities.get(id);
    float3 viscSum = make_float3(0.f, 0.f, 0.f);
    for(int i = 0; i < PARTICLES_COUNT; ++i) {
        if (i == id) {
            continue;
        }
        float3 r = positions.get(i) - myPos;
        float distanceSq = length_squared(r);
        if (distanceSq > EPSILON && distanceSq < NEIGH_RADIUS_SQUARED) {
            float distance = sqrtf(distanceSq);
            float3 dir = r/distance;
            float densityB = densities[i];
            float pressureB = params.stiffness*max(.0f, densityB - params.restDensity);

            // Here with minus sign, particles would be attracting.
            pressureForce += ((pressureA + pressureB)*smoothingKernelDerivative(distance)/(2.0f*densityB))*dir;
            viscSum += (viscosityLaplacian(distance)/densityB) * (velocities.get(i) - myVel);
        }
    }
    // velocities.add(id, TIME_STEP*pressureForce/densityA);
    float3 a = pressureForce/densityA + params.viscosity*viscSum;
    a.y -= params.gravity;
    accelerations.set(id, a);
}
}
Simulator::Simulator(graphics::points_mesh& particleMesh, simParams& params): 
    interop(particleMesh.getVBO(), PARTICLES_COUNT), 
    particlesPositions(PARTICLES_COUNT), 
    particlesVelocities(PARTICLES_COUNT),
    particlesAccelerations(PARTICLES_COUNT),
    simulationParams(params)
{
    std::vector<float> vx, vy, vz;
    vx.reserve(PARTICLES_COUNT), vy.reserve(PARTICLES_COUNT), vz.reserve(PARTICLES_COUNT);

    if (particleMesh.getVertices().size() != PARTICLES_COUNT) {
        throw std::runtime_error("Simulator: mesh vertex count != PARTICLES_COUNT");
    }

    const auto& vertices = particleMesh.getVertices();
    std::for_each(vertices.begin(), vertices.end(), [&](const graphics::Vec3& v) {
        vx.push_back(v.x);
        vy.push_back(v.y);
        vz.push_back(v.z);
    });

    particlesVelocities.setZero();
    particlesAccelerations.setZero();
    particlesPositions.copyFromHost(vx.data(), vy.data(), vz.data());
    HANDLE_ERROR(cudaMalloc((void**)&densities, PARTICLES_COUNT*sizeof(float)));

    calibrateRestDensity(vx, vy, vz);
}

Simulator::~Simulator() {
    HANDLE_ERROR(cudaFree(densities));
}

void Simulator::simulationStep() {
    utils::cuThreads particlesTh(PARTICLES_COUNT);


    // calculate overall pressures on every particle
    calculateDensities<<<particlesTh.blocks, particlesTh.threadsPerBlock>>>(particlesPositions.view(), densities);
    calculatePressureForces<<<particlesTh.blocks, particlesTh.threadsPerBlock>>>(particlesPositions.view(), particlesVelocities.view(), particlesAccelerations.view(), densities, simulationParams);
    
    // propagate computed velocities into positions
    // This kernel also occasionally handle collisions
    propagateVelocities<<<particlesTh.blocks, particlesTh.threadsPerBlock>>>(particlesPositions.view(), particlesVelocities.view(), particlesAccelerations.view());

    HANDLE_ERROR(cudaGetLastError());

    HANDLE_ERROR(cudaDeviceSynchronize());

}

void Simulator::calibrateRestDensity(const std::vector<float>& vx, const std::vector<float>& vy, const std::vector<float>& vz) {
    utils::cuThreads particlesTh(PARTICLES_COUNT);

    calculateDensities<<<particlesTh.blocks, particlesTh.threadsPerBlock>>>(particlesPositions.view(), densities);
    HANDLE_ERROR(cudaGetLastError());

    std::vector<float> hostDensities(PARTICLES_COUNT);
    HANDLE_ERROR(cudaMemcpy(hostDensities.data(), densities, PARTICLES_COUNT*sizeof(float), cudaMemcpyDeviceToHost));

    double sum = 0.0;
    int n = 0;

    for (unsigned int i = 0; i < PARTICLES_COUNT; ++i) {
        float x = vx[i], y = vy[i], z = vz[i];
        bool interior = (x > XMIN + NEIGH_RADIUS && x < XMAX - NEIGH_RADIUS &&
            y > YMIN + NEIGH_RADIUS && y < YMAX - NEIGH_RADIUS &&
            z > ZMIN + NEIGH_RADIUS && z < ZMAX - NEIGH_RADIUS);
        if (interior) { 
            sum += hostDensities[i];
            n++;
        }
    }
    if (n == 0) {
        throw std::runtime_error("calibrateRestDensity: no interior particles (box narrower than 2*NEIGH_RADIUS?)");
    }
    simulationParams.restDensity = static_cast<float>(sum / n) * REST_DENSITY_FACTOR;
    simulationParams.updateDerived();
    printf("Calibrated rest density: %f (from %d interior particles)\n", simulationParams.restDensity, n);
}
void Simulator::visualizePositions()
{
    interop.mapPointsOnParticles(particlesPositions);
}
}

