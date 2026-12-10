#version 120

varying vec2 texCoord;
varying vec2 lightCoord;
varying vec4 vertexColor;

void main() {
    gl_Position = ftransform();
    texCoord = gl_MultiTexCoord0.st;
    lightCoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    vertexColor = gl_Color;
}
