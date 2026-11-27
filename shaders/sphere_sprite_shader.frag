#version 330 core

uniform mat4 view;
uniform mat4 projection;
uniform float radius;

out vec4 FragColor;

in vec3 worldCenter;
in vec3 viewCenter;
in vec3 vColor;

uniform vec3 lightDir = normalize(vec3(1.0, 1.0, 1.0)); // Directional light (in world or view space)

void main() {
    // Convert point coordinate from [0, 1] to [-1, 1]
    vec2 coord = gl_PointCoord * 2.0 - 1.0;
    coord.y = -coord.y;

    float dist2 = dot(coord, coord);
    if (dist2 > 1.0)
        discard; // Outside the circle

    // Reconstruct a hemisphere normal (Z points out of screen)
    vec3 normal = normalize(vec3(coord, sqrt(1.0 - dist2)));

    // Fake lighting using a fixed light direction
    float diffuse = max(dot(normal, lightDir), 0.0);
    vec3 color = vColor * (0.25 + 0.75*diffuse);

    vec3 posView = viewCenter + normal * radius;
    vec4 clip = projection * vec4(posView, 1.0);
    gl_FragDepth = clip.z / clip.w * 0.5 + 0.5;

    FragColor = vec4(color, 1.0);
}
