#pragma once
#include <vector>
#include "../graphics/mesh/mesh.hpp"
#include "data/sim_params.cuh"
#include "interop/gl_interop.cuh"

namespace simulation {

class Simulator {
private:
    glInterop interop;
    cudaVec3 particlesPositions;
    cudaVec3 particlesVelocities;
    cudaVec3 particlesAccelerations;
    float* densities;
    simParams& simulationParams;

public:
    Simulator(graphics::points_mesh& particleMesh, simParams& params);
    ~Simulator();

    void simulationStep();
    void visualizePositions();
    void calibrateRestDensity(const std::vector<float>& vx, const std::vector<float>& vy, const std::vector<float>& vz);
};
}
