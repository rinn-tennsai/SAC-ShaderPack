#version 120

#define WATER_TINT 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Water color strength (1.0 = default)
#define WATER_GLINT 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Animated water shimmer strength
#define WATER_REFLECTION 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Screen-space water reflection strength
#define NIGHT_DARKNESS 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Night and cave darkness

uniform sampler2D gtexture;
uniform int worldTime;
uniform float frameTimeCounter;
varying vec2 texCoord;
varying vec2 lightCoord;
varying vec4 vertexColor;

void main() {
    vec4 color = texture2D(gtexture, texCoord) * vertexColor;
    vec3 clearWaterColor = color.rgb * vec3(0.70, 0.92, 1.18);
    color.rgb = mix(color.rgb, clearWaterColor, WATER_TINT);

    float wave = sin((texCoord.x + texCoord.y * 0.35) * 220.0
                     + frameTimeCounter * 2.0);
    float shimmerWave = pow(max(wave, 0.0), 10.0);
    vec3 shimmerColor = min(color.rgb * 1.6 + vec3(0.05, 0.10, 0.18), vec3(1.0));
    color.rgb = mix(color.rgb, shimmerColor, shimmerWave * 0.1 * WATER_GLINT);

    float timeOfDay = float(worldTime);
    float nightAmount = 0.0;
    if (timeOfDay < 1000.0) {
        nightAmount = 1.0 - smoothstep(0.0, 1000.0, timeOfDay);
    } else if (timeOfDay >= 12000.0) {
        nightAmount = smoothstep(12000.0, 13500.0, timeOfDay)
                    * (1.0 - smoothstep(22500.0, 24000.0, timeOfDay));
    }
    float skyLight = smoothstep(0.10, 0.65, lightCoord.y);
    float caveDarkness = 1.0 - skyLight;
    float ambientDarkness = max(nightAmount, caveDarkness);
    float blockLightProtection = 1.0 - smoothstep(0.05, 0.65, lightCoord.x);
    float darknessAmount = min(ambientDarkness * 0.38 * NIGHT_DARKNESS * 4.0
                               * blockLightProtection, 0.85);
    color.rgb *= 1.0 - darknessAmount;

    // Keep the original alpha so vanilla water transparency is preserved.
    float depthValue = floor(clamp(gl_FragCoord.z, 0.0, 1.0) * 65535.0 + 0.5);
    float depthHigh = floor(depthValue / 256.0);
    float depthLow = depthValue - depthHigh * 256.0;
    /* DRAWBUFFERS:02 */
    gl_FragData[0] = color;
    gl_FragData[1] = vec4(1.0, depthHigh / 255.0, clamp(lightCoord.y, 0.0, 1.0), depthLow / 255.0);
}
