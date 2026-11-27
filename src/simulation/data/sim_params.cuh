#pragma once
#include "../../global/constants.hpp"

namespace simulation {

struct simParams { 
    float restDensity = REST_DENSITY;
    float stiffness = STIFFNESS_PRESSURE; 
    float mass = MASS; 
    float viscosity = VISCOSITY; 
    float gravity = GRAVITY;

    float invRestDensity = 1.0f / REST_DENSITY;

    void updateDerived() {
        invRestDensity = 1.0f / restDensity;
    }
};
}
