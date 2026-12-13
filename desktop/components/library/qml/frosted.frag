// SPDX-License-Identifier: GPL-2.0-or-later
#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 surfaceSize;
    vec2 sceneSize;
    vec4 sceneRect;
    float cornerRadius;
    float blurRadius;
};
layout(binding = 1) uniform sampler2D source;
void main() {
    vec2 p = (qt_TexCoord0 - .5) * surfaceSize;
    float radius = min(cornerRadius, min(surfaceSize.x, surfaceSize.y) * .5);
    vec2 q = abs(p) - surfaceSize * .5 + radius;
    float distance = min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - radius;
    float coverage = 1.0 - smoothstep(-max(fwidth(distance), .65), 0.0, distance);
    vec2 uv = sceneRect.xy + qt_TexCoord0 * sceneRect.zw;
    // A symmetric Gaussian kernel: blur throughout, with no lens displacement.
    vec4 color = vec4(0.0);
    float total = 0.0;
    for (int y = -4; y <= 4; ++y) {
        for (int x = -4; x <= 4; ++x) {
            vec2 offset = vec2(x, y);
            float weight = exp(-dot(offset, offset) / 8.0);
            vec2 sampleUv = clamp(uv + offset * (blurRadius / 4.0) / sceneSize, vec2(.001), vec2(.999));
            color += texture(source, sampleUv) * weight;
            total += weight;
        }
    }
    fragColor = color / total * coverage * qt_Opacity;
}
