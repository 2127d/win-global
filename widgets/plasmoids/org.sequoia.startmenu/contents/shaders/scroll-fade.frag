// SPDX-License-Identifier: MIT
#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float fadeStart;
    float fadeStrength;
    float topFadeStrength;
};
layout(binding = 1) uniform sampler2D source;
void main()
{
    float fade = smoothstep(fadeStart, 1.0, qt_TexCoord0.y);
    float topFade = 1.0 - smoothstep(0.0, 1.0 - fadeStart, qt_TexCoord0.y);
    fragColor = texture(source, qt_TexCoord0) * qt_Opacity
        * (1.0 - fadeStrength * fade) * (1.0 - topFadeStrength * topFade);
}
