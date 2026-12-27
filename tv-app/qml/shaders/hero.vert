#version 440
// everything in hero.frag that runs in straight lines over the picture, worked out at the corners only
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 at;       // where in each picture
layout(location = 1) out vec3 dark;     // the side's first line, how far past its stop, the change of slope there
layout(location = 2) out vec3 dusk;     // the foot's three lines: the lowest of them counts (each is flatter than the last)
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float on0;
    float on1;
    float sx0;
    float sy0;
    float sx1;
    float sy1;
    vec4 deep;
    vec4 side;
    vec4 foot;
    float footTo;
};
out gl_PerVertex { vec4 gl_Position; };

void main()
{
    vec2 c = qt_MultiTexCoord0 - 0.5;
    at = vec4(c * vec2(sx0, sy0), c * vec2(sx1, sy1)) + 0.5;
    float x = qt_MultiTexCoord0.x, t = (qt_MultiTexCoord0.y - foot.x) / (1.0 - foot.x);
    float s1 = (side.z - side.x) / side.y, s2 = (side.w - side.z) / (1.0 - side.y);
    dark = vec3(side.x + s1 * x, x - side.y, s2 - s1);
    dusk = vec3(foot.z / foot.y * t,
                foot.z + (footTo - foot.z) / (foot.w - foot.y) * (t - foot.y),
                1.0 + (1.0 - footTo) / (1.0 - foot.w) * (t - 1.0));
    gl_Position = qt_Matrix * qt_Vertex;
}
