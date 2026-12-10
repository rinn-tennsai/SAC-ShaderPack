#version 120

uniform sampler2D gtexture;
uniform sampler2D lightmap;
uniform vec4 entityColor;
uniform float blindness;
uniform float alphaTestRef;

varying vec4 vertexColor;
varying vec2 texCoord;
varying vec2 lightCoord;

void main() {
    vec4 color = texture2D(gtexture, texCoord) * vertexColor;
    if (color.a < alphaTestRef) discard;

    vec3 light = (1.0 - blindness) * texture2D(lightmap, lightCoord).rgb;
    color.rgb *= light;
    color.rgb = mix(color.rgb, entityColor.rgb, entityColor.a);

    /* DRAWBUFFERS:013 */
    gl_FragData[0] = color;
    gl_FragData[1] = vec4(1.0 - clamp(lightCoord.x, 0.0, 1.0), 0.0, 0.0, 1.0);
    gl_FragData[2] = vec4(0.0, 0.0, 1.0, 1.0);
}
