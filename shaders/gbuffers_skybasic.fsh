#version 120

#define SKY_NIGHT_TINT 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Night sky color strength (1.0 = default)
#define NIGHT_DARKNESS 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Night and cave darkness
#define DUSK_WARMTH_BASE3 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Dawn and dusk warmth
#define STAR_TWINKLE_BASE2 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Star twinkle strength
#define RAIN_MOOD_BASE5 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Rainy color strength

uniform int worldTime;
uniform float frameTimeCounter;
uniform float rainStrength;
varying vec4 vertexColor;

void main() {
    vec4 color = vertexColor;
    float timeOfDay = float(worldTime);
    float nightAmount = 0.0;

    if (timeOfDay < 1000.0) {
        nightAmount = 1.0 - smoothstep(0.0, 1000.0, timeOfDay);
    } else if (timeOfDay >= 12000.0) {
        nightAmount = smoothstep(12000.0, 13500.0, timeOfDay)
                    * (1.0 - smoothstep(22500.0, 24000.0, timeOfDay));
    }

    vec3 coolSky = color.rgb * vec3(0.62, 0.78, 1.10);
    float darknessTintCompensation = 1.0 + max(NIGHT_DARKNESS * 4.0 - 1.0, 0.0) * 0.20;
    float tintStrength = 1.0 - exp(-nightAmount * SKY_NIGHT_TINT / darknessTintCompensation);
    color.rgb = mix(color.rgb, coolSky, tintStrength);

    float duskAmount = smoothstep(10500.0, 12000.0, timeOfDay)
                     * (1.0 - smoothstep(12000.0, 13500.0, timeOfDay));
    float dawnAmount = 0.0;
    if (timeOfDay >= 22500.0) {
        dawnAmount = smoothstep(22500.0, 24000.0, timeOfDay);
    } else if (timeOfDay < 1500.0) {
        dawnAmount = 1.0 - smoothstep(0.0, 1500.0, timeOfDay);
    }
    float warmAmount = min(max(duskAmount, dawnAmount) * 1.35 * DUSK_WARMTH_BASE3, 1.0);
    vec3 warmSky = color.rgb * vec3(1.30, 0.92, 0.70);
    color.rgb = mix(color.rgb, warmSky, warmAmount);

    float skyLuminance = dot(color.rgb, vec3(0.2126, 0.7152, 0.0722));
    float starMask = smoothstep(0.30, 0.55, skyLuminance) * nightAmount;
    float starPhase = frameTimeCounter * 1.7
                    + floor(gl_FragCoord.x / 3.0) * 17.0
                    + floor(gl_FragCoord.y / 3.0) * 29.0;
    float starBrightness = 0.80 + 0.35 * STAR_TWINKLE_BASE2 * sin(starPhase);
    float twinkleAmount = min(starMask * 1.30 * STAR_TWINKLE_BASE2, 1.0);
    color.rgb = mix(color.rgb, color.rgb * starBrightness, twinkleAmount);

    float rainyAmount = min(rainStrength * 3.00 * RAIN_MOOD_BASE5, 1.0);
    vec3 rainySky = color.rgb * vec3(0.72, 0.86, 1.12);
    color.rgb = mix(color.rgb, rainySky, rainyAmount);

    float skyDarkness = min(nightAmount * 0.35 * NIGHT_DARKNESS * 4.0, 0.75);
    color.rgb *= 1.0 - skyDarkness;

    gl_FragData[0] = color;
}
