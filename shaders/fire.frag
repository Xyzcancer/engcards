#version 460 core
#include <flutter/runtime_effect.glsl>

precision mediump float;

uniform vec2 uSize;
uniform float uTime;
uniform float uIntensity; // 0..1, higher = hotter/brighter flame

out vec4 fragColor;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash(i);
    float b = hash(i + vec2(1.0, 0.0));
    float c = hash(i + vec2(0.0, 1.0));
    float d = hash(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
    float v = 0.0;
    float amp = 0.5;
    for (int i = 0; i < 4; i++) {
        v += amp * noise(p);
        p *= 2.0;
        amp *= 0.5;
    }
    return v;
}

void main() {
    vec2 uv = FlutterFragCoord() / uSize;
    // Flutter coords: uv.y = 0 at TOP, uv.y = 1 at BOTTOM.
    // Use uv.y directly so "hot base" maps to bottom of widget.
    // Flow upward over time (decreasing uv.y) — sample from below up.
    vec2 nUv = vec2(uv.x * 2.5 + sin(uTime + uv.y * 6.0) * 0.15,
                    uv.y * 4.0 + uTime * 1.5);
    float n = fbm(nUv);
    // Vertical fall-off — flame strongest at base (uv.y=1), fades to top.
    float vFade = uv.y;
    // Horizontal teardrop — wider at base, narrower at top.
    float widthAtY = 0.20 + uv.y * 0.35;
    float hFade = 1.0 - smoothstep(widthAtY * 0.7, widthAtY, abs(uv.x - 0.5));
    float flame = n * vFade * hFade;
    flame = smoothstep(0.20, 0.55, flame);
    // Hotter at the core, redder at the edges.
    vec3 cHot = vec3(1.0, 0.95, 0.55);
    vec3 cMid = vec3(1.0, 0.55, 0.10);
    vec3 cCold = vec3(0.75, 0.10, 0.00);
    vec3 col = mix(cCold, cMid, smoothstep(0.0, 0.5, flame));
    col = mix(col, cHot, smoothstep(0.55, 1.0, flame));
    col *= mix(0.85, 1.35, uIntensity);
    float alpha = smoothstep(0.0, 0.25, flame);
    fragColor = vec4(col * alpha, alpha);
}
