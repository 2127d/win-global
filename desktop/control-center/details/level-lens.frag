// SPDX-License-Identifier: MIT
// Bake with qsb --qt6 --qsbversion 64 -o level-lens.frag.qsb level-lens.frag
#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * size;
    float r = min(size.x, size.y) * 0.5;
    vec2 axis = size * 0.5 - r;
    vec2 q = p - clamp(p, -axis, axis);
    float d = length(q);
    float edge = smoothstep(0.48 * r, r, d);
    // Magnify the center and return to the original track at the rolled lip.
    vec2 uv = qt_TexCoord0 - q * (0.42 * (1.0 - edge)) / size;
    vec4 sampleColor = texture(source, uv);
    vec2 normal = q / max(d, 0.01);
    float light = dot(normal, vec2(-0.50, -0.866));
    float glint = edge * (0.12 + 0.62 * pow(abs(light), 4.0));
    float coverage = 1.0 - smoothstep(r - fwidth(d), r, d);
    fragColor = mix(sampleColor, vec4(1.0), glint) * (qt_Opacity * coverage);
}
