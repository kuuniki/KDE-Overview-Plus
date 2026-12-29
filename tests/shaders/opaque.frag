#version 440
// Draws a picture without mixing it with what is behind it, which is all a picture without holes needs.
// Compile after a change: qsb --glsl "100 es,300 es,120,150" -o ../../package/contents/ui/app/shaders/opaque.frag.qsb opaque.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
};
layout(binding = 1) uniform sampler2D source;

void main()
{
    fragColor = vec4(texture(source, qt_TexCoord0).rgb, 1.0);
}
