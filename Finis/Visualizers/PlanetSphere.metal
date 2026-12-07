#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

namespace {
    constexpr sampler linearClamp(coord::normalized, address::clamp_to_edge, filter::linear);
    constant float haloWidth = 0.06;

    half luminance(half3 color) {
        return dot(color, half3(0.2126h, 0.7152h, 0.0722h));
    }

    half noDataMask(half3 color) {
        return 1.0h - smoothstep(0.02h, 0.07h, luminance(color));
    }

    float2 centered(float2 position, float2 size, float radius) {
        float2 p = (position - size * 0.5) / radius;
        return float2(p.x, -p.y);
    }

    float2 roll(float2 p, float angle) {
        float c = cos(angle), s = sin(angle);
        return float2(c * p.x - s * p.y, s * p.x + c * p.y);
    }
}

[[ stitchable ]] half4 planetSphere(
    float2 position, half4 color, float2 size, float radius, float pixelScale,
    texture2d<half> map, float rotation, float2 tilt, float3 light,
    half4 atmosphere, float atmosphereStrength, half4 tint, float tintAmount, float haze,
    half4 fill, float exposure
) {
    float2 p = centered(position, size, radius);
    float r = length(p);
    float3 l = normalize(light);
    float facing = dot(p / max(r, 1e-4), l.xy);

    float glow = pow(saturate(1.0 - (r - 1.0) / haloWidth), 3.0) * atmosphereStrength * 0.5 * smoothstep(-0.3, 0.6, facing);
    half4 halo = half4(atmosphere.rgb, 1.0h) * half(r > 1.0 ? glow : 0.0);

    float edge = 1.0 - smoothstep(1.0 - 1.5 / (radius * pixelScale), 1.0, r);
    if (edge <= 0.0) {
        return halo;
    }

    float3 n = float3(p, sqrt(saturate(1.0 - r * r)));
    float2 xy = roll(n.xy, tilt.x);
    float cp = cos(tilt.y), sp = sin(tilt.y);
    float3 body = float3(xy.x, cp * xy.y + sp * n.z, -sp * xy.y + cp * n.z);
    float u = fract(atan2(body.x, body.z) * (0.5 / M_PI_F) + 0.5 - rotation);
    float v = 0.5 - asin(clamp(body.y, -1.0, 1.0)) / M_PI_F;
    half3 c = map.sample(linearClamp, float2(u, v)).rgb;

    if (fill.a > 0.0h) {
        half noData = noDataMask(c);
        half nearby = 0.25h * (noDataMask(map.sample(linearClamp, float2(u, v - 0.015)).rgb)
            + noDataMask(map.sample(linearClamp, float2(u, v + 0.015)).rgb)
            + noDataMask(map.sample(linearClamp, float2(u - 0.008, v)).rgb)
            + noDataMask(map.sample(linearClamp, float2(u + 0.008, v)).rgb));
        c = mix(c, fill.rgb, max(noData, nearby * 0.8h) * fill.a);
    }
    c *= half(exposure);

    half3 colorized = mix(luminance(c) * tint.rgb / max(luminance(tint.rgb), 0.01h), tint.rgb, half(haze));
    c = mix(c, colorized, half(tintAmount));

    float ndl = dot(n, l);
    float lit = 0.06 + 0.94 * smoothstep(-0.12, 1.0, ndl);
    c *= half(lit * (0.8 + 0.2 * n.z));
    c += atmosphere.rgb * half(pow(1.0 - n.z, 2.5) * atmosphereStrength * smoothstep(-0.25, 0.6, ndl));

    return half4(saturate(c), 1.0h) * half(edge) + halo * half(1.0 - edge);
}

[[ stitchable ]] half4 planetRings(
    float2 position, half4 color, float2 size, float radius, float pixelScale,
    texture2d<half> rings, float2 bounds, float2 tilt, float front
) {
    float2 q = roll(centered(position, size, radius), tilt.x);
    if ((q.y < 0.0) != (front > 0.5)) {
        return half4(0.0h);
    }
    float distance = length(float2(q.x, q.y / sin(tilt.y)));
    float u = (distance - bounds.x) / (bounds.y - bounds.x);
    float feather = 1.0 / ((bounds.y - bounds.x) * radius * pixelScale);
    float edge = smoothstep(0.0, feather, u) * (1.0 - smoothstep(1.0 - feather, 1.0, u));
    if (edge <= 0.0) {
        return half4(0.0h);
    }
    half3 c = rings.sample(linearClamp, float2(u, 0.5)).rgb * half3(1.0h, 0.95h, 0.86h);
    half alpha = saturate(luminance(c) * 1.6h) * half(edge);
    return half4(min(c * half(edge), alpha), alpha);
}
