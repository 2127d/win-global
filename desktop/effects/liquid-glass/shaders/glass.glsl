// SPDX-License-Identifier: GPL-2.0-or-later
// Applied to the composited backdrop BEFORE the application paints its content.
uniform sampler2D rawBackdrop;
uniform vec4 glassFrame;
uniform vec4 glassRadius;
uniform vec2 glassTextureSize;
uniform float glassRefraction;
uniform float glassRim;
uniform float glassClarityRim;
uniform float glassScale;
uniform float glassLensStrength;
uniform float glassEdgeClarity;
uniform float glassCenterClarity;
uniform float glassEdgeThickness;
uniform vec3 glassLight;
uniform float glassLightStrength;
uniform float glassFeather;
// Negative for the regular window shader. Tray geometry uses premultiplied
// coverage so the original scene remains untouched outside the rounded edge.
uniform float islandOpacity;
uniform float islandClip;

float glassDistance(vec2 p) {
    return sdfRoundedBox(p, glassFrame.xy, glassFrame.zw, glassRadius);
}

vec4 islandBackdrop(vec2 coordinate, vec2 point) {
    vec2 p = point - glassFrame.xy;
    vec2 halfSize = glassFrame.zw;
    float radius = min(glassRadius.x, min(halfSize.x, halfSize.y));
    vec2 q = abs(p) - halfSize + radius;
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
    float aa = max(0.78, fwidth(d) * 0.78);
    float coverage = 1.0 - smoothstep(-aa, aa, d);
    if (islandClip != 0.0) {
        coverage *= smoothstep(0.0, 24.0 * glassScale, halfSize.y + islandClip * p.y);
    }
    float depth = max(-d, 0.0);

    // Keep the silhouette exact while easing the normal where a straight
    // side meets the arc. Small pills need a shallow bevel and a calm center.
    float shoulder = min(3.0 * glassScale, radius * 0.18);
    vec2 curve = 0.5 * (q + sqrt(q*q + vec2(shoulder * shoulder)));
    vec2 n = sign(p) * curve / max(length(curve), 0.001);
    float shortAxis = min(halfSize.x, halfSize.y);
    float width = max(1.0, min(glassRim, min(shortAxis * 0.57, 18.0 * glassScale)));
    float t = clamp(depth / width, 0.0, 1.0);
    // Keep the existing bevel width, but steepen the outer arc. The
    // slope still reaches zero before the undisturbed face of the card.
    float slope = 0.91 * (1.0 - t) * (1.0 - 0.42 * t);
    vec3 normal = vec3(n * slope, sqrt(1.0 - slope*slope));
    vec3 ray = refract(vec3(0.0, 0.0, -1.0), normal, 1.0/1.45);
    float thickness = min(shortAxis * 1.28, 46.0 * glassScale);
    vec2 bend = ray.xy / max(-ray.z, 0.01) * thickness * glassRefraction / (34.0 * glassScale);
    bend -= p * glassLensStrength * 0.19;
    vec2 uv = coordinate + bend * vec2(1.0, -1.0) / glassTextureSize;
    vec2 delta = halfpixel * max(offset, 1.0);
    uv = clamp(uv, delta * 2.0, 1.0 - delta * 2.0);
    // Smaller sampling footprint near the rim. Feathered highlights follow
    // the light direction; no hard secondary stroke around the control.
    float edge = 1.0 - smoothstep(0.0, width, depth);
    delta *= 1.0 - 0.48 * edge;
    vec3 soft = texture(texUnit, uv).rgb * 4.0;
    soft += texture(texUnit, uv + delta).rgb + texture(texUnit, uv - delta).rgb;
    soft += texture(texUnit, uv + vec2(delta.x, -delta.y)).rgb;
    soft += texture(texUnit, uv + vec2(-delta.x, delta.y)).rgb;
    // Retain more of the refracted scene at the lip without sharpening
    // wallpaper detail under text or changing the ordinary window shader.
    float clarity = mix(glassCenterClarity * 0.42, glassEdgeClarity, edge * sqrt(edge));
    vec3 tint = mix(soft / 8.0, texture(rawBackdrop, uv).rgb, clarity);
    vec3 color = (vec4(tint, 1.0) * colorMatrix).rgb;
    // Compress the brightest and darkest parts of the blurred backdrop
    // before the tray paints its palette tint and text. Keep midtones and
    // hue, and leave small rim glints free to reach white.
    float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
    float excess = max(luma - 0.48, 0.0);
    float peak = 0.48 + excess / (1.0 + 4.2 * excess);
    color *= min(1.0, peak / max(luma, 0.001));
    color += vec3(0.125) * (1.0 - smoothstep(0.0, 0.28, luma));
    float axis = dot(n, normalize(glassLight.xy));
    float key = pow(max(axis, 0.0), 3.0);
    float bounce = pow(max(-axis, 0.0), 4.0);
    float lip = 1.0 - smoothstep(0.0, 1.85 * glassScale + aa * 0.45, depth);
    float glow = exp(-depth / max(1.0, 0.52 * glassEdgeThickness));
    float intensity = glassLightStrength * smoothstep(0.0, glassScale, glassEdgeThickness);
    float reflection = intensity * (lip * (0.93 + 2.10 * key + 1.82 * bounce) + glow * (0.18 + 0.54 * key + 0.16 * bounce));
    color *= 1.0 - intensity * (0.18 + 0.42 * max(-axis, 0.0)) * edge * (1.0 - lip);
    color = mix(color, vec3(1.0), 0.38 * (1.0 - exp(-reflection / 0.38)));
    return vec4(color, 1.0) * (coverage * islandOpacity);
}

vec4 glassBackdrop(vec2 coordinate, vec2 point) {
    if (islandOpacity >= 0.0) return islandBackdrop(coordinate, point);
    float distance = glassDistance(point);
    float depth = max(-distance, 0.0);
    float epsilon = max(glassScale * 0.5, 0.5);
    vec2 gradient = vec2(glassDistance(point + vec2(epsilon, 0.0)) - glassDistance(point - vec2(epsilon, 0.0)),
                         glassDistance(point + vec2(0.0, epsilon)) - glassDistance(point - vec2(0.0, epsilon)));
    if (max(max(glassRadius.x, glassRadius.y), max(glassRadius.z, glassRadius.w)) < glassScale) {
        vec2 localNormal = point - glassFrame.xy;
        vec2 sideDistance = abs(localNormal) - glassFrame.zw;
        float blend = smoothstep(-2.0 * glassScale, 2.0 * glassScale, sideDistance.x - sideDistance.y);
        gradient = sign(localNormal) * vec2(blend, 1.0 - blend);
    }
    vec2 outward = gradient / max(length(gradient), 0.0001);
    float rim = 1.0 - smoothstep(0.0, glassRim, depth);
    float bevel = 0.88 * rim;
    vec3 normal = vec3(outward * bevel, sqrt(1.0 - bevel * bevel));
    // Snell's law, air -> glass (IOR 1.45). Fixed screen-space light, no shimmer.
    vec3 ray = refract(vec3(0.0, 0.0, -1.0), normal, 1.0 / 1.45);
    vec2 displacement = ray.xy / max(-ray.z, 0.1) * glassRefraction * 2.0;
    // A shallow aspheric lens bends the broad interior as well as the bevel.
    // Move samples toward the center; the capped displacement also bounds damage.
    vec2 local = point - glassFrame.xy;
    vec2 normalized = local / max(glassFrame.zw, vec2(1.0));
    float radial = clamp(dot(normalized, normalized) * 0.5, 0.0, 1.0);
    displacement -= local * glassLensStrength * (0.30 + 0.70 * radial);
    float travel = length(displacement);
    displacement *= min(1.0, 64.0 * glassScale / max(travel, 0.001));
    vec2 sampleUV = coordinate + displacement * vec2(1.0, -1.0) / glassTextureSize;
    // Every tap stays inside the captured backdrop; no edge-wrapped pixels.
    vec2 guard = halfpixel * (2.0 * offset + 1.0);
    sampleUV = clamp(sampleUV, guard, vec2(1.0) - guard);
    vec4 sum = texture(texUnit, sampleUV + vec2(-halfpixel.x * 2.0, 0.0) * offset);
    sum += texture(texUnit, sampleUV + vec2(-halfpixel.x, halfpixel.y) * offset) * 2.0;
    sum += texture(texUnit, sampleUV + vec2(0.0, halfpixel.y * 2.0) * offset);
    sum += texture(texUnit, sampleUV + vec2(halfpixel.x, halfpixel.y) * offset) * 2.0;
    sum += texture(texUnit, sampleUV + vec2(halfpixel.x * 2.0, 0.0) * offset);
    sum += texture(texUnit, sampleUV + vec2(halfpixel.x, -halfpixel.y) * offset) * 2.0;
    sum += texture(texUnit, sampleUV + vec2(0.0, -halfpixel.y * 2.0) * offset);
    sum += texture(texUnit, sampleUV + vec2(-halfpixel.x, -halfpixel.y) * offset) * 2.0;
    // Preserve visible features in the lens rim instead of blurring away the bend.
    // Clarity is independent of geometry, so zero-warp comparison isolates distortion.
    float clarityRim = 1.0 - smoothstep(0.0, glassClarityRim, depth);
    float clarity = mix(glassCenterClarity, glassEdgeClarity, pow(clarityRim, 0.7));
    vec4 color = mix(sum / 12.0, texture(rawBackdrop, sampleUV), clarity) * colorMatrix;
    vec3 halfVector = normalize(normalize(glassLight) + vec3(0.0, 0.0, 1.0));
    float specular = pow(max(dot(normal, halfVector), 0.0), 48.0) * bevel;
    float fresnel = 0.04 + 0.96 * pow(1.0 - normal.z, 5.0);
    float edge = exp(-depth / (1.7 * glassScale));
    float keyLight = max(dot(outward, normalize(glassLight.xy)), 0.0);
    float opposite = max(dot(outward, -normalize(glassLight.xy)), 0.0);
    float highlight = glassLightStrength * (specular * 2.0 + edge * (0.25 + keyLight) + fresnel * bevel);
    color.rgb *= 1.0 - glassLightStrength * opposite * bevel * 0.23;
    color.rgb = mix(color.rgb, vec3(1.0), 0.40 * (1.0 - exp(-highlight / 0.40)));
    // A polished outer lip, broad shoulder and inset shade describe solid glass
    // thickness. The normal follows the rounded perimeter and the scene light.
    float thickness = max(glassEdgeThickness, glassScale);
    float enabled = smoothstep(0.0, glassScale, glassEdgeThickness);
    float lip = 1.0 - smoothstep(0.65 * glassScale, 1.85 * glassScale, depth);
    // pow(x, 2.0) is undefined for negative x in GLSL. Both profiles
    // cross zero inside the bevel, so square them directly on every GPU.
    float u = (depth - thickness * 0.36) / (thickness * 0.42);
    float v = (depth - thickness) / (thickness * 0.30 + glassScale);
    float shoulder = exp(-u * u);
    float innerShade = exp(-v * v);
    float polish = enabled * (0.55 + glassLightStrength)
        * (lip * (0.18 + 0.48 * keyLight) + shoulder * (0.065 + 0.15 * keyLight));
    color.rgb *= 1.0 - enabled * innerShade * (0.10 + 0.15 * opposite);
    color.rgb = mix(color.rgb, vec3(1.0), 0.42 * (1.0 - exp(-polish / 0.42)));
    if (glassFeather > 0.0) {
        // Fade into the unwarped scene just INSIDE the integer mask.
        float aa = max(1.25, fwidth(distance) * 1.25);
        color = mix(texture(rawBackdrop, coordinate), color, smoothstep(0.0, aa, depth));
    }
    return color;
}
