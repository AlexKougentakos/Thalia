#version 440
// the page's artwork in one pass: two pictures fading over each other, dark from the left, the dusk towards
// the rows. as separate full-screen layers this took a small chip half of every frame. blended the way
// the layers were: picture one, picture two over it, then the two gradients
layout(location = 0) in vec4 at;
layout(location = 1) in vec3 dark;
layout(location = 2) in vec3 dusk;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float on0;      // how far each picture is in
    float on1;
    float sx0;      // crop to fill, centred
    float sy0;
    float sx1;
    float sy1;
    vec4 deep;      // what the foot ends in
    vec4 side;      // darkness at the left edge, a stop (x, darkness), at the right edge
    vec4 foot;      // where the foot starts (y), a stop (share of the foot, cover), a second stop's place
    float footTo;   // and its cover; solid at the bottom
};
layout(binding = 1) uniform sampler2D pic0;
layout(binding = 2) uniform sampler2D pic1;

void main()
{
    vec3 col = vec3(0.0);
    // the one behind only while it can be seen
    if (on0 > 0.0 && on1 < 1.0) col = texture(pic0, at.xy).rgb * on0;
    if (on1 > 0.0) col = mix(col, texture(pic1, at.zw).rgb, on1);
    float left = dark.x + dark.z * max(dark.y, 0.0);
    float a = clamp(min(min(dusk.x, dusk.y), dusk.z), 0.0, 1.0);
    // half a step of noise: dark gradients show no bands
    float noise = (fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715)))) - 0.5) / 255.0;
    fragColor = vec4(col * ((1.0 - left) * (1.0 - a)) + (deep.rgb * a + noise), 1.0) * qt_Opacity;
}
