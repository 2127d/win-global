#version 440
// SPDX-License-Identifier: MIT
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    vec2 maskSize;
    float phase;
    float intensity;
    float darkness;
    float hueShift;
    float hueSpread;
    float saturationScale;
};
layout(binding = 1) uniform sampler2D titleMask;
const float TAU = 6.28318530718;

float cloud(vec2 p, vec2 center, vec2 radius) {
    vec2 q = (p - center) / radius;
    return exp(-dot(q,q) * 1.7);
}
vec3 atmosphere(vec2 uv) {
    float t = phase * TAU;
    float aspect = resolution.x / max(resolution.y, 1.0);
    vec2 p = (uv - 0.5) * vec2(aspect, 1.0);
    float breath = 0.5 + 0.5 * sin(8.0*t - 0.8);
    float swell = mix(0.74, 1.32, breath);
    // Slow refraction through an imaginary, gently curved frosted wall.
    float wall = smoothstep(-0.30, 0.55, p.x + 0.10*sin(t + p.y*2.0));
    p += wall * vec2(0.025*sin(2.0*t + p.y*5.0), 0.017*cos(t + p.x*4.0));
    vec3 baseTop = mix(vec3(0.804,0.894,1.0), vec3(0.025,0.040,0.085), darkness);
    vec3 baseBottom = mix(vec3(0.725,0.839,0.980), vec3(0.045,0.070,0.150), darkness);
    vec3 color = mix(baseTop, baseBottom, uv.y*0.40);
    float edgeLeft = cloud(p, vec2(-aspect*0.55, 0.20*sin(t)), vec2(0.40,0.59));
    float edgeRight = cloud(p, vec2(aspect*0.57, -0.18 + 0.25*cos(t)), vec2(0.43,0.59));
    color = mix(color, mix(vec3(0.51,0.20,0.96), vec3(0.30,0.075,0.65), darkness), edgeLeft*0.76);
    color = mix(color, mix(vec3(0.62,0.25,1.0), vec3(0.39,0.10,0.77), darkness), edgeRight*0.78);
    float lilac = cloud(p, vec2(0.31*cos(2.0*t),0.48), vec2(0.69,0.25));
    color = mix(color, mix(vec3(0.72,0.58,0.98), vec3(0.20,0.13,0.43), darkness), lilac*0.43);
    // The hero: a blue body visibly expands and contracts behind the title.
    vec2 q = p + vec2(0.038*sin(4.0*p.y + 2.0*t), 0.035*sin(5.0*p.x - 3.0*t));
    float blue = cloud(q, vec2(0.05*sin(2.0*t), 0.018*cos(3.0*t)), vec2(0.51,0.29)*swell);
    color = mix(color, mix(vec3(0.08,0.36,0.97), vec3(0.055,0.29,0.87), darkness), clamp(blue*0.98*intensity, 0.0, 0.98));
    float cobalt = cloud(q, vec2(-0.15*swell, 0.10), vec2(0.27,0.20)*swell);
    color = mix(color, mix(vec3(0.035,0.19,0.83), vec3(0.025,0.10,0.48), darkness), cobalt*0.64*min(intensity,1.0));
    float cyan = cloud(q, vec2(0.23*swell, -0.08), vec2(0.22,0.16)*swell);
    color = mix(color, mix(vec3(0.29,0.77,1.0), vec3(0.14,0.55,0.98), darkness), cyan*0.70);
    // A translucent flowing contour: movement behind the frosted wall.
    float ribbon = p.y - (0.22*sin(2.4*p.x + t) + 0.14);
    float rim = exp(-pow(ribbon/0.009,2.0));
    float veil = exp(-pow(ribbon/0.10,2.0));
    color = mix(color, mix(vec3(0.86,0.93,1.0), vec3(0.26,0.43,0.77), darkness), veil*0.10 + rim*0.12);
    float sheen = exp(-pow((p.x - 0.30 - 0.08*sin(t) + p.y*0.28)/0.08,2.0));
    color = mix(color, vec3(1.0), sheen*mix(0.11,0.035,darkness)*wall);
    return color;
}
vec3 paletteColor(vec3 rgb) {
    // Keep the original Blue Hour render exact, including its glass highlights.
    if (hueShift == 0.0 && hueSpread == 1.0 && saturationScale == 1.0) return rgb;
    vec4 K = vec4(0.0, -1.0/3.0, 2.0/3.0, -1.0);
    vec4 p = mix(vec4(rgb.bg, K.wz), vec4(rgb.gb, K.xy), step(rgb.b, rgb.g));
    vec4 q = mix(vec4(p.xyw, rgb.r), vec4(rgb.r, p.yzx), step(p.x, rgb.r));
    float d = q.x - min(q.w, q.y);
    vec3 hsv = vec3(abs(q.z + (q.w - q.y) / (6.0*d + 1e-10)), d / (q.x + 1e-10), q.x);
    float hueDistance = fract(hsv.x - .61 + 1.5) - .5;
    hsv.x = fract(.61 + hueShift + hueDistance * hueSpread + 1.0);
    hsv.y *= saturationScale;
    vec3 channels = abs(fract(hsv.xxx + vec3(0.0, 2.0/3.0, 1.0/3.0))*6.0 - 3.0);
    return hsv.z * mix(vec3(1.0), clamp(channels - 1.0, 0.0, 1.0), hsv.y);
}
void main() {
    vec2 uv = qt_TexCoord0;
    vec3 color = atmosphere(uv);
    float a = texture(titleMask, uv).a;
    float shadow = texture(titleMask, uv - vec2(0.0,3.0)/maskSize).a;
    color = mix(color, vec3(0.06,0.13,0.32), shadow*0.20*(1.0-a));
    if (a > 0.001) {
        // Only the lettering needs the four extra bevel texture samples.
        vec2 px = 1.5 / maskSize;
        float left = texture(titleMask, uv - vec2(px.x,0)).a;
        float right = texture(titleMask, uv + vec2(px.x,0)).a;
        float top = texture(titleMask, uv - vec2(0,px.y)).a;
        float bottom = texture(titleMask, uv + vec2(0,px.y)).a;
        vec2 bevel = vec2(left-right, top-bottom);
        vec2 refractUv = uv + bevel*0.010 + vec2(0.016*sin(uv.y*32.0),0.020);
        vec3 glass = atmosphere(refractUv);
        // Clear blue glass with a white crown, a cool lower edge, and slow glints.
        float localY = (uv.y-0.5) / 0.155 + 0.5;
        float crown = pow(clamp(1.0-localY,0.0,1.0),3.0);
        glass = mix(glass, mix(vec3(0.91,0.97,1.0), vec3(0.66,0.83,1.0), darkness),
                    mix(0.32,0.24,darkness) + crown*mix(0.48,0.40,darkness));
        float glint = exp(-pow((uv.x + uv.y*0.15 - (0.50 + 0.32*sin(phase*TAU)))/0.035,2.0));
        glass += glint*0.10;
        float light = clamp(-bevel.x*0.4 - bevel.y*0.8,0.0,1.0);
        float shade = clamp(bevel.x*0.3 + bevel.y*0.6,0.0,1.0);
        glass = mix(glass, vec3(1.0), light*0.88);
        glass = mix(glass, vec3(0.11,0.28,0.54), shade*0.44);
        color = mix(color,glass,a);
    }
    fragColor = vec4(paletteColor(color),1.0) * qt_Opacity;
}
