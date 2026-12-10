#version 120

/*
const int colortex2Format = RGBA8;
*/

#define UNDERWATER_TINT_BASE15 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Underwater color strength
#define VIGNETTE 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Screen edge shading strength
#define SHADOW_STRENGTH 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Shadow darkness
#define SHADOW_SOFTNESS 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Shadow edge softness
#define SHADOW_ROUGHNESS 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Shadow edge roughness
#define FOG_STRENGTH 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Distance fog strength
#define WATER_REFLECTION 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Screen-space water reflection strength
#define NIGHT_DARKNESS 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0] Night and cave darkness
#define DEBUG_WATER_REFLECTION 0 // 0=off, 1=reflection, 2=hit confidence, 3=fresnel, 4=reflection direction world Y, 5=water/hand mask
#define DEBUG_SHADOWS 0 // [0 1 2 3 4 5 6 7 8 9 10] Shadow debug view

const int shadowMapResolution = 8192; // [1024 2048 4096 8192]
uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex3;
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
uniform sampler2D depthtex2;
uniform sampler2D shadowtex0;
uniform sampler2D shadowtex1;
uniform int isEyeInWater;
uniform int worldTime;
uniform float aspectRatio;
uniform float viewWidth;
uniform float viewHeight;
uniform float frameTimeCounter;
uniform float far;
uniform vec3 fogColor;
uniform vec3 skyColor;
uniform vec3 cameraPosition;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferProjection;
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;
varying vec2 texcoord;

float getShadowVisibility(vec2 screenCoord, float depth, out float opaqueVisibility, out float blockerGap) {
    opaqueVisibility = 1.0;
    blockerGap = 0.0;
    vec3 ndcPosition = vec3(screenCoord, depth) * 2.0 - 1.0;
    vec4 viewPosition = gbufferProjectionInverse * vec4(ndcPosition, 1.0);
    viewPosition /= viewPosition.w;
    vec4 playerPosition = gbufferModelViewInverse * viewPosition;
    vec4 shadowPosition = shadowProjection * shadowModelView * playerPosition;
    shadowPosition.z -= 0.0020 * shadowPosition.w;
    vec3 shadowCoord = shadowPosition.xyz / shadowPosition.w * 0.5 + 0.5;
    float smoothRadius = max(0.75, 3.0 - SHADOW_ROUGHNESS);

    if (shadowCoord.x <= 0.0 || shadowCoord.x >= 1.0 ||
        shadowCoord.y <= 0.0 || shadowCoord.y >= 1.0 ||
        shadowCoord.z <= 0.0 || shadowCoord.z >= 1.0) {
        return 1.0;
    }

    float centerDepth = texture2D(shadowtex0, shadowCoord.xy).r;
    if (centerDepth < shadowCoord.z) {
        float depthScale = max(abs(shadowProjection[2][2]) * 0.5, 0.00001);
        blockerGap = (shadowCoord.z - centerDepth) / depthScale;
    }
    float penumbraFade = smoothstep(0.0, 12.0, blockerGap);
    float distanceSoftness = mix(1.0, 2.0, penumbraFade);

    float visibilitySum = 0.0;
    float opaqueVisibilitySum = 0.0;
    for (int x = -2; x <= 2; x++) {
        for (int y = -2; y <= 2; y++) {
            vec2 offset = vec2(float(x), float(y)) * (SHADOW_SOFTNESS * 0.18) * smoothRadius * distanceSoftness
                        / float(shadowMapResolution);
            vec2 sampleCoord = shadowCoord.xy + offset;
            if (sampleCoord.x <= 0.0 || sampleCoord.x >= 1.0 ||
                sampleCoord.y <= 0.0 || sampleCoord.y >= 1.0) {
                visibilitySum += 1.0;
                opaqueVisibilitySum += 1.0;
            } else {
                float allDepth = texture2D(shadowtex0, sampleCoord).r;
                float opaqueDepth = texture2D(shadowtex1, sampleCoord).r;
                visibilitySum += step(shadowCoord.z, allDepth);
                opaqueVisibilitySum += step(shadowCoord.z, opaqueDepth);
            }
        }
    }
    opaqueVisibility = opaqueVisibilitySum / 25.0;
    return visibilitySum / 25.0;
}

vec3 reconstructViewPosition(vec2 screenCoord, float depth) {
    vec3 ndcPosition = vec3(screenCoord, depth) * 2.0 - 1.0;
    vec4 viewPosition = gbufferProjectionInverse * vec4(ndcPosition, 1.0);
    return viewPosition.xyz / viewPosition.w;
}

float decodeWaterDepth(vec4 waterInfo) {
    float depthHigh = floor(waterInfo.g * 255.0 + 0.5);
    float depthLow = floor(waterInfo.a * 255.0 + 0.5);
    return (depthHigh * 256.0 + depthLow) / 65535.0;
}

bool reflectionSampleBlocked(vec2 sampleCoord) {
    float allDepth = texture2D(depthtex0, sampleCoord).r;
    float opaqueDepth = texture2D(depthtex1, sampleCoord).r;
    float noHandDepth = texture2D(depthtex2, sampleCoord).r;
    float waterMask = texture2D(colortex2, sampleCoord).r;
    const float depthEpsilon = 0.00002;

    // depthtex1 excludes translucent geometry; depthtex2 also excludes the hand.
    return waterMask >= 0.5 || allDepth + depthEpsilon < opaqueDepth ||
           allDepth + depthEpsilon < noHandDepth ||
           opaqueDepth + depthEpsilon < noHandDepth;
}

bool hasForegroundOverWater(vec2 screenCoord, float waterDepth) {
    const float depthEpsilon = 0.00002;
    float allDepth = texture2D(depthtex0, screenCoord).r;
    if (allDepth + depthEpsilon < waterDepth) return true;
    float centerOpaqueDepth = texture2D(depthtex1, screenCoord).r;
    float centerNoHandDepth = texture2D(depthtex2, screenCoord).r;
    if (centerOpaqueDepth + depthEpsilon < centerNoHandDepth &&
        centerOpaqueDepth + depthEpsilon < waterDepth) return true;

    vec2 texelSize = vec2(1.0 / viewWidth, 1.0 / viewHeight);
    for (int x = -1; x <= 1; x++) {
        for (int y = -1; y <= 1; y++) {
            if (x == 0 && y == 0) continue;
            vec2 sampleCoord = screenCoord + vec2(float(x), float(y)) * texelSize;
            if (sampleCoord.x <= 0.0 || sampleCoord.x >= 1.0 ||
                sampleCoord.y <= 0.0 || sampleCoord.y >= 1.0) continue;

            vec4 neighborWaterInfo = texture2D(colortex2, sampleCoord);
            if (neighborWaterInfo.r >= 0.5) {
                float neighborWaterDepth = decodeWaterDepth(neighborWaterInfo);
                float neighborAllDepth = texture2D(depthtex0, sampleCoord).r;
                if (neighborAllDepth + depthEpsilon < neighborWaterDepth) return true;
            }

            float opaqueDepth = texture2D(depthtex1, sampleCoord).r;
            float noHandDepth = texture2D(depthtex2, sampleCoord).r;
            // A hand pixel remains in depthtex1 but is removed from depthtex2.
            if (opaqueDepth + depthEpsilon < noHandDepth &&
                opaqueDepth + depthEpsilon < waterDepth) return true;
        }
    }
    return false;
}

bool reflectionHitBlocked(vec2 sampleCoord) {
    vec2 texelSize = vec2(1.0 / viewWidth, 1.0 / viewHeight);
    for (int x = -1; x <= 1; x++) {
        for (int y = -1; y <= 1; y++) {
            vec2 neighborCoord = sampleCoord + vec2(float(x), float(y)) * texelSize;
            if (neighborCoord.x <= 0.0 || neighborCoord.x >= 1.0 ||
                neighborCoord.y <= 0.0 || neighborCoord.y >= 1.0) continue;
            if (reflectionSampleBlocked(neighborCoord)) return true;
        }
    }
    return false;
}

bool traceWaterReflection(vec3 origin, vec3 rayDirection, out vec3 reflectionColor,
                          out vec2 reflectionCoord, out float reflectionDistance,
                          out float hitQuality) {
    reflectionColor = vec3(0.0);
    reflectionCoord = vec2(0.0);
    reflectionDistance = 0.0;
    hitQuality = 0.0;

    // Rays pointing toward the camera cannot produce stable screen-space hits.
    if (rayDirection.z >= -0.0001) return false;

    float previousDistance = 0.08;
    float rayDistance = 0.08;
    float previousDepthDifference = -1.0;
    float hitNear = 0.0;
    float hitFar = 0.0;
    bool foundHit = false;
    for (int i = 0; i < 128; i++) {
        if (rayDistance > 22.0) break;
        vec3 rayPosition = origin + rayDirection * rayDistance;
        float rayLinearDepth = max(-rayPosition.z, 0.0);
        float thickness = 0.04 + 0.035 * rayLinearDepth;
        float rayStep = max(0.02, thickness * 0.75 / max(abs(rayDirection.z), 0.05));
        vec4 clipPosition = gbufferProjection * vec4(rayPosition, 1.0);
        if (clipPosition.w <= 0.0) {
            break;
        }

        vec2 sampleCoord = clipPosition.xy / clipPosition.w * 0.5 + 0.5;
        if (sampleCoord.x <= 0.0 || sampleCoord.x >= 1.0 ||
            sampleCoord.y <= 0.0 || sampleCoord.y >= 1.0) {
            break;
        }

        float allDepth = texture2D(depthtex0, sampleCoord).r;
        float sceneDepth = texture2D(depthtex1, sampleCoord).r;
        float noHandDepth = texture2D(depthtex2, sampleCoord).r;
        float waterMask = texture2D(colortex2, sampleCoord).r;
        bool hasHandOrTransparent = allDepth + 0.00002 < sceneDepth ||
                                    allDepth + 0.00002 < noHandDepth ||
                                    sceneDepth + 0.00002 < noHandDepth;
        if (sceneDepth < 0.999999 && waterMask < 0.5 && !hasHandOrTransparent) {
            float sceneLinearDepth = -reconstructViewPosition(sampleCoord, sceneDepth).z;
            float depthDifference = rayLinearDepth - sceneLinearDepth;
            if (previousDepthDifference < 0.0 && depthDifference >= 0.0 &&
                depthDifference < thickness) {
                hitNear = previousDistance;
                hitFar = rayDistance;
                foundHit = true;
                break;
            }
            previousDepthDifference = depthDifference;
        } else {
            previousDepthDifference = -1.0;
        }
        previousDistance = rayDistance;
        rayDistance += rayStep;
    }
    if (!foundHit) return false;

    for (int refine = 0; refine < 5; refine++) {
        float midDistance = 0.5 * (hitNear + hitFar);
        vec3 rayPosition = origin + rayDirection * midDistance;
        vec4 clipPosition = gbufferProjection * vec4(rayPosition, 1.0);
        if (clipPosition.w <= 0.0) return false;
        vec2 sampleCoord = clipPosition.xy / clipPosition.w * 0.5 + 0.5;
        if (sampleCoord.x <= 0.0 || sampleCoord.x >= 1.0 ||
            sampleCoord.y <= 0.0 || sampleCoord.y >= 1.0) return false;
        float sceneDepth = texture2D(depthtex1, sampleCoord).r;
        float sceneLinearDepth = -reconstructViewPosition(sampleCoord, sceneDepth).z;
        if (-rayPosition.z >= sceneLinearDepth) hitFar = midDistance;
        else hitNear = midDistance;
    }

    float finalDistance = hitFar;
    vec3 finalPosition = origin + rayDirection * finalDistance;
    vec4 finalClip = gbufferProjection * vec4(finalPosition, 1.0);
    vec2 finalCoord = finalClip.xy / finalClip.w * 0.5 + 0.5;
    float finalDepth = texture2D(depthtex1, finalCoord).r;
    float sceneLinearDepth = -reconstructViewPosition(finalCoord, finalDepth).z;
    float thickness = 0.04 + 0.035 * (-finalPosition.z);
    float depthDifference = max(-finalPosition.z - sceneLinearDepth, 0.0);
    if (reflectionHitBlocked(finalCoord)) return false;

    reflectionColor = texture2D(colortex0, finalCoord).rgb;
    reflectionCoord = finalCoord;
    reflectionDistance = finalDistance;
    hitQuality = 1.0 - smoothstep(thickness * 0.55, thickness, depthDifference);
    return true;
}

vec3 applyWaterReflection(vec3 sceneColor, vec2 screenCoord, float depth) {
    vec4 waterInfo = texture2D(colortex2, screenCoord);

#if DEBUG_WATER_REFLECTION == 5
    if (waterInfo.r < 0.5) return vec3(0.0);
    float debugWaterDepth = decodeWaterDepth(waterInfo);
    bool debugForeground = hasForegroundOverWater(screenCoord, debugWaterDepth);
    return debugForeground ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
#endif

    if (isEyeInWater != 0 || WATER_REFLECTION <= 0.0 || waterInfo.r < 0.5) {
        return sceneColor;
    }

    float decodedWaterDepth = decodeWaterDepth(waterInfo);
    if (hasForegroundOverWater(screenCoord, decodedWaterDepth)) {
        return sceneColor;
    }

    vec3 viewPosition = reconstructViewPosition(screenCoord, depth);
    vec3 viewDirection = normalize(viewPosition);
    vec3 baseNormal = normalize((gbufferModelView * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
    float baseFacing = max(dot(baseNormal, -viewDirection), 0.0);
    vec3 worldPosition = cameraPosition
                       + (gbufferModelViewInverse * vec4(viewPosition, 1.0)).xyz;
    float waveX = sin(worldPosition.x * 0.37 + worldPosition.z * 0.17
                      + frameTimeCounter * 0.55);
    float waveZ = cos(worldPosition.z * 0.31 - worldPosition.x * 0.13
                      + frameTimeCounter * 0.48);
    float rippleDistanceFade = 1.0 - smoothstep(10.0, 24.0, length(viewPosition));
    float rippleAngleFade = smoothstep(0.08, 0.30, baseFacing);
    float rippleStrength = 0.012 * rippleDistanceFade * rippleAngleFade;
    vec3 rippleNormalWorld = vec3(waveX, 0.0, waveZ) * rippleStrength;
    vec3 rippleNormalView = (gbufferModelView * vec4(rippleNormalWorld, 0.0)).xyz;
    vec3 surfaceNormal = normalize((gbufferModelView * vec4(0.0, 1.0, 0.0, 0.0)).xyz
                                   + rippleNormalView);
    if (dot(surfaceNormal, -viewDirection) < 0.0) {
        surfaceNormal = -surfaceNormal;
    }
    vec3 reflectionDirection = normalize(reflect(viewDirection, surfaceNormal));

    vec3 reflectionColor;
    vec2 reflectionCoord;
    float reflectionDistance;
    float hitQuality;
    vec3 worldReflectionDirection = normalize(
        (gbufferModelViewInverse * vec4(reflectionDirection, 0.0)).xyz);
    float skyBlend = smoothstep(-0.10, 0.30, worldReflectionDirection.y);
    vec3 environmentColor = mix(fogColor, skyColor, skyBlend);
    float waterSkyLight = texture2D(colortex2, screenCoord).b;
    float timeOfDay = float(worldTime);
    float nightAmount = 0.0;
    if (timeOfDay < 1000.0) {
        nightAmount = 1.0 - smoothstep(0.0, 1000.0, timeOfDay);
    } else if (timeOfDay >= 12000.0) {
        nightAmount = smoothstep(12000.0, 13500.0, timeOfDay)
                    * (1.0 - smoothstep(22500.0, 24000.0, timeOfDay));
    }
    float skyFallbackStrength = smoothstep(0.05, 0.75, waterSkyLight)
                              * (1.0 - 0.98 * nightAmount
                                 * clamp(NIGHT_DARKNESS, 0.0, 1.0));
    environmentColor *= skyFallbackStrength;

    bool hitScene = traceWaterReflection(viewPosition + reflectionDirection * 0.08,
                                         reflectionDirection, reflectionColor,
                                         reflectionCoord, reflectionDistance, hitQuality);
    float edgeFade = 0.0;
    float distanceFade = 0.0;
    float hitConfidence = 0.0;
    if (hitScene) {
        float edgeDistance = min(min(reflectionCoord.x, 1.0 - reflectionCoord.x),
                                 min(reflectionCoord.y, 1.0 - reflectionCoord.y));
        edgeFade = smoothstep(0.0, 0.08, edgeDistance);
        distanceFade = 1.0 - smoothstep(15.0, 22.0, reflectionDistance);
        hitConfidence = edgeFade * distanceFade * hitQuality;
    }

    float viewFacing = max(dot(surfaceNormal, -viewDirection), 0.0);
    float fresnel = mix(0.04, 1.0, pow(1.0 - viewFacing, 3.0));
    float reflectionAmount = clamp(WATER_REFLECTION, 0.0, 2.0) * fresnel;
    reflectionColor = mix(environmentColor, reflectionColor, hitConfidence);
    reflectionColor *= vec3(0.88, 0.96, 1.08);

#if DEBUG_WATER_REFLECTION == 1
    return min(reflectionColor * reflectionAmount, vec3(1.0));
#elif DEBUG_WATER_REFLECTION == 2
    return vec3(hitConfidence);
#elif DEBUG_WATER_REFLECTION == 3
    return vec3(fresnel);
#elif DEBUG_WATER_REFLECTION == 4
    return vec3(worldReflectionDirection.y * 0.5 + 0.5);
#endif

    return min(sceneColor + reflectionColor * reflectionAmount, vec3(1.0));
}

void main() {
    vec4 color = texture2D(colortex0, texcoord);
    float depth = texture2D(depthtex0, texcoord).r;

#if DEBUG_SHADOWS > 0
    {
        float blockerGap = 0.0;
        float opaqueVisibility = 1.0;
        float visibility = 1.0;
        if (depth < 0.999999) {
            visibility = getShadowVisibility(texcoord, depth, opaqueVisibility, blockerGap);
        }

        float blockLightData = texture2D(colortex1, texcoord).r;
        float blockLightLevel = 1.0 - blockLightData;
        float blockLightShadowFade = 1.0 - smoothstep(0.04, 0.65, blockLightLevel);
        float timeOfDay = float(worldTime);
        float nightAmount = 0.0;
        if (timeOfDay < 1000.0) {
            nightAmount = 1.0 - smoothstep(0.0, 1000.0, timeOfDay);
        } else if (timeOfDay >= 12000.0) {
            nightAmount = smoothstep(12000.0, 13500.0, timeOfDay)
                        * (1.0 - smoothstep(22500.0, 24000.0, timeOfDay));
        }
        float distanceFade = smoothstep(0.0, 24.0, blockerGap);
        float distanceStrength = mix(1.0, 0.55, distanceFade);
        float combinedShadow = max((1.0 - visibility) * distanceStrength,
                                   1.0 - opaqueVisibility);
        float shadowAmount = combinedShadow * 0.675 * SHADOW_STRENGTH
                           * mix(1.0, 0.30, nightAmount) * blockLightShadowFade;

#if DEBUG_SHADOWS == 1
        color.rgb = vec3(clamp(shadowAmount, 0.0, 1.0));
#elif DEBUG_SHADOWS == 2
        color.rgb = vec3(visibility);
#elif DEBUG_SHADOWS == 3
        color.rgb = vec3(opaqueVisibility);
#elif DEBUG_SHADOWS == 4
        color.rgb = vec3(clamp(blockerGap / 24.0, 0.0, 1.0));
#elif DEBUG_SHADOWS == 5
        color.rgb = vec3(blockLightData);
#elif DEBUG_SHADOWS == 6
        float depth0 = texture2D(depthtex0, texcoord).r;
        float depth1 = texture2D(depthtex1, texcoord).r;
        float depth2 = texture2D(depthtex2, texcoord).r;
        const float handDepthEpsilon = 0.00002;
        bool handCandidate = depth0 + handDepthEpsilon < depth2 &&
                             depth1 + handDepthEpsilon < depth2;
        bool transparentFront = depth0 + handDepthEpsilon < depth1;
        if (handCandidate) color.rgb = vec3(1.0, 0.0, 0.0);
        else if (transparentFront) color.rgb = vec3(0.0, 0.25, 1.0);
        else color.rgb = vec3(0.0, 1.0, 0.0);
#elif DEBUG_SHADOWS == 7
        color.rgb = vec3(texture2D(depthtex0, texcoord).r,
                         texture2D(depthtex1, texcoord).r,
                         texture2D(depthtex2, texcoord).r);
#elif DEBUG_SHADOWS == 8
        color.rgb = vec3(color.a);
#elif DEBUG_SHADOWS == 9
        vec4 entityMask = texture2D(colortex3, texcoord);
        if (entityMask.r > 0.5) color.rgb = vec3(1.0, 0.0, 0.0);
        else if (entityMask.b > 0.5) color.rgb = vec3(0.0, 0.0, 1.0);
        else color.rgb = vec3(0.0, 1.0, 0.0);
#elif DEBUG_SHADOWS == 10
        vec4 entityMask = texture2D(colortex3, texcoord);
        if (entityMask.r > 0.5 || entityMask.b > 0.5) {
            color.rgb = vec3(clamp(shadowAmount, 0.0, 1.0));
        } else {
            color.rgb = vec3(0.0, 0.12, 0.0);
        }
#else
        color.rgb = vec3(1.0, 0.0, 1.0);
#endif
#if DEBUG_SHADOWS != 8
        // Keep debug visualizations opaque so entity cutout alpha cannot look like a shadow hole.
        color.a = 1.0;
#endif
        /* DRAWBUFFERS:0 */
        gl_FragData[0] = color;
        return;
    }
#endif

#if DEBUG_WATER_REFLECTION > 0
    color.rgb = applyWaterReflection(color.rgb, texcoord, depth);
    /* DRAWBUFFERS:0 */
    gl_FragData[0] = color;
    return;
#endif

    color.rgb = applyWaterReflection(color.rgb, texcoord, depth);

    if (depth < 0.999999 && SHADOW_STRENGTH > 0.0) {
        float blockerGap = 0.0;
        float opaqueVisibility = 1.0;
        float visibility = getShadowVisibility(texcoord, depth, opaqueVisibility, blockerGap);
        float distanceFade = smoothstep(0.0, 24.0, blockerGap);
        float distanceStrength = mix(1.0, 0.55, distanceFade);
        float softShadow = (1.0 - visibility) * distanceStrength;
        float opaqueShadow = 1.0 - opaqueVisibility;
        float combinedShadow = max(softShadow, opaqueShadow);
        float blockLightLevel = 1.0 - texture2D(colortex1, texcoord).r;
        float blockLightShadowFade = 1.0 - smoothstep(0.04, 0.65, blockLightLevel);
        float timeOfDay = float(worldTime);
        float nightAmount = 0.0;
        if (timeOfDay < 1000.0) {
            nightAmount = 1.0 - smoothstep(0.0, 1000.0, timeOfDay);
        } else if (timeOfDay >= 12000.0) {
            nightAmount = smoothstep(12000.0, 13500.0, timeOfDay)
                        * (1.0 - smoothstep(22500.0, 24000.0, timeOfDay));
        }
        float shadowAmount = combinedShadow * 0.675 * SHADOW_STRENGTH
                           * mix(1.0, 0.30, nightAmount) * blockLightShadowFade;
        color.rgb *= 1.0 - shadowAmount;
    }

    if (isEyeInWater == 1) {
        vec3 underwaterColor = color.rgb * vec3(0.62, 0.90, 1.14);
        vec3 deepWaterColor = color.rgb * vec3(0.42, 0.78, 1.28);
        vec3 baseWaterColor = mix(color.rgb, underwaterColor, 0.525);
        float tintLevel = UNDERWATER_TINT_BASE15;
        if (tintLevel <= 1.0) {
            color.rgb = mix(color.rgb, baseWaterColor, tintLevel);
        } else {
            color.rgb = mix(baseWaterColor, deepWaterColor, tintLevel - 1.0);
        }
    }

    if (depth < 0.999999 && isEyeInWater == 0 && FOG_STRENGTH > 0.0) {
        vec4 entityMask = texture2D(colortex3, texcoord);
        bool firstPersonHand = entityMask.b > 0.5;
        if (!firstPersonHand) {
            vec3 viewPosition = reconstructViewPosition(texcoord, depth);
            float viewDistance = length(viewPosition);
            float renderDistance = max(far, 64.0);
            float fogStart = renderDistance * 0.62;
            float fogEnd = renderDistance * 0.98;
            float fogProgress = smoothstep(fogStart, fogEnd, viewDistance);
            float fogAmount = 1.0 - exp(-fogProgress * 1.5 * FOG_STRENGTH);
            color.rgb = mix(color.rgb, fogColor, clamp(fogAmount, 0.0, 1.0));
        }
    }

    vec2 centeredCoords = (texcoord - vec2(0.5)) * vec2(aspectRatio, 1.0);
    float edgeAmount = smoothstep(0.30, 0.85, length(centeredCoords));
    color.rgb *= 1.0 - edgeAmount * 0.24 * VIGNETTE;

    /* DRAWBUFFERS:0 */
    gl_FragData[0] = color;
}
