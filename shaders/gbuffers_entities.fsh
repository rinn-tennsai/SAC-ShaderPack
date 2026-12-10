#version 120

uniform sampler2D gtexture;
uniform sampler2D lightmap;
uniform vec4 entityColor;
uniform float blindness;
uniform float alphaTestRef;
uniform int worldTime;

varying vec4 vertexColor;
varying vec2 texCoord;
varying vec2 lightCoord;

void main() {
    vec4 color = texture2D(gtexture, texCoord) * vertexColor;
    if (color.a < alphaTestRef) discard;

    vec3 light = (1.0 - blindness) * texture2D(lightmap, lightCoord).rgb;

    // Neutralize the vanilla night-sky lightmap tint on entities; keep block-lit mobs colored.
    float timeOfDay = float(worldTime);
    float nightAmount = 0.0;
    if (timeOfDay < 1000.0) {
        nightAmount = 1.0 - smoothstep(0.0, 1000.0, timeOfDay);
    } else if (timeOfDay >= 12000.0) {
        nightAmount = smoothstep(12000.0, 13500.0, timeOfDay)
                    * (1.0 - smoothstep(22500.0, 24000.0, timeOfDay));
    }
    float ambientNight = nightAmount
                       * smoothstep(0.05, 0.35, lightCoord.y)
                       * (1.0 - smoothstep(0.02, 0.20, lightCoord.x));
    float lightLuminance = dot(light, vec3(0.2126, 0.7152, 0.0722));
    light = mix(light, vec3(lightLuminance), ambientNight * 0.85);

    color.rgb *= light;
    color.rgb = mix(color.rgb, entityColor.rgb, entityColor.a);

    /* DRAWBUFFERS:013 */
    gl_FragData[0] = color;
    gl_FragData[1] = vec4(1.0 - clamp(lightCoord.x, 0.0, 1.0), 0.0, 0.0, 1.0);
    gl_FragData[2] = vec4(1.0, 0.0, 0.0, 1.0);
}
