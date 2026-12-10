#version 120

#define SATURATION 1.0 // [0.8 0.9 1.0 1.1 1.2] Overall color saturation
#define NIGHT_TINT 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Night color strength (1.0 = default)
#define NIGHT_DARKNESS 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Night and cave darkness
#define DUSK_WARMTH_BASE3 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Dawn and dusk warmth
#define RAIN_MOOD_BASE5 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Rainy color strength
#define TORCH_WARMTH_BASE5 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Local light warmth

uniform sampler2D gtexture;
uniform int worldTime;
uniform float rainStrength;
uniform float frameTimeCounter;
varying vec2 texCoord;
varying vec2 lightCoord;
varying vec4 vertexColor;

void main() {
    vec4 color = texture2D(gtexture, texCoord) * vertexColor;
    float luminance = dot(color.rgb, vec3(0.2126, 0.7152, 0.0722));
    color.rgb = mix(vec3(luminance), color.rgb, SATURATION);

    // Add a restrained, cool blue cast at night without changing the sun or sky position.
    float timeOfDay = float(worldTime);
    float nightAmount = 0.0;
    if (timeOfDay < 1000.0) {
        nightAmount = 1.0 - smoothstep(0.0, 1000.0, timeOfDay);
    } else if (timeOfDay >= 12000.0) {
        nightAmount = smoothstep(12000.0, 13500.0, timeOfDay)
                    * (1.0 - smoothstep(22500.0, 24000.0, timeOfDay));
    }
    vec3 coolNightColor = color.rgb * vec3(0.74, 0.88, 1.18);
    float darknessTintCompensation = 1.0 + max(NIGHT_DARKNESS * 4.0 - 1.0, 0.0) * 0.20;
    color.rgb = mix(color.rgb, coolNightColor,
                    nightAmount * NIGHT_TINT / darknessTintCompensation);

    float duskAmount = smoothstep(10500.0, 12000.0, timeOfDay)
                     * (1.0 - smoothstep(12000.0, 13500.0, timeOfDay));
    float dawnAmount = 0.0;
    if (timeOfDay >= 22500.0) {
        dawnAmount = smoothstep(22500.0, 24000.0, timeOfDay);
    } else if (timeOfDay < 1500.0) {
        dawnAmount = 1.0 - smoothstep(0.0, 1500.0, timeOfDay);
    }
    float warmAmount = min(max(duskAmount, dawnAmount) * 1.05 * DUSK_WARMTH_BASE3, 1.0);
    vec3 warmColor = color.rgb * vec3(1.22, 0.91, 0.72);
    color.rgb = mix(color.rgb, warmColor, warmAmount);

    float rainAmount = min(rainStrength * 3.00 * RAIN_MOOD_BASE5, 1.0);
    float rainLuminance = dot(color.rgb, vec3(0.2126, 0.7152, 0.0722));
    vec3 rainyColor = mix(vec3(rainLuminance), color.rgb, 0.75) * vec3(0.90, 0.96, 1.08);
    color.rgb = mix(color.rgb, rainyColor, rainAmount);

    float blockLight = smoothstep(0.10, 0.55, lightCoord.x);
    float skyLight = smoothstep(0.10, 0.65, lightCoord.y);
    float localLightAmount = blockLight * (1.0 - skyLight * 0.65);
    float torchFlicker = 0.97 + 0.03 * sin(frameTimeCounter * 5.0 + lightCoord.x * 24.0);
    float extraWarmth = clamp(TORCH_WARMTH_BASE5 - 1.0, 0.0, 1.0);
    vec3 warmLightColor = color.rgb * mix(vec3(1.20, 0.91, 0.68),
                                         vec3(1.42, 0.82, 0.52), extraWarmth);
    float torchAmount = min(localLightAmount * 1.75 * TORCH_WARMTH_BASE5, 1.0) * torchFlicker;
    color.rgb = mix(color.rgb, warmLightColor, torchAmount);

    float caveDarkness = 1.0 - skyLight;
    float ambientDarkness = max(nightAmount, caveDarkness);
    float blockLightProtection = 1.0 - smoothstep(0.05, 0.65, lightCoord.x);
    float darknessAmount = min(ambientDarkness * 0.38 * NIGHT_DARKNESS * 4.0
                               * blockLightProtection, 0.85);
    color.rgb *= 1.0 - darknessAmount;

    /* DRAWBUFFERS:01 */
    gl_FragData[0] = color;
    gl_FragData[1] = vec4(1.0 - clamp(lightCoord.x, 0.0, 1.0), 0.0, 0.0, 1.0);
}
