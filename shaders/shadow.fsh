#version 120

uniform sampler2D gtexture;
varying vec2 texCoord;
varying vec4 vertexColor;

void main() {
    vec4 color = texture2D(gtexture, texCoord) * vertexColor;
    if (color.a < 0.1) {
        discard;
    }
    gl_FragData[0] = color;
}
