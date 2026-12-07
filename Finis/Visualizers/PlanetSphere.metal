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

    enum Variant { standard, aurora, frost, eclipse, infrared, golden };

    constant half3 icy = half3(0.74h, 0.87h, 1.0h);
    constant half3 thermalStops[] = {
        half3(0.1h, 0.02h, 0.22h), half3(0.55h, 0.03h, 0.42h), half3(0.92h, 0.12h, 0.12h),
        half3(1.0h, 0.52h, 0.05h), half3(1.0h, 0.95h, 0.7h)
    };
    constant half3 goldStops[] = {
        half3(0.18h, 0.1h, 0.02h), half3(0.58h, 0.36h, 0.08h), half3(0.93h, 0.7h, 0.26h),
        half3(1.0h, 0.9h, 0.6h), half3(1.0h, 0.98h, 0.9h)
    };

    struct Surface {
        float2 position;
        float2 p;
        float3 n;
        float2 uv;
        float3 light;
        float pixels;
    };

    half3 ramp(constant half3 *stops, float x) {
        float i = saturate(x) * 3.999;
        return mix(stops[int(i)], stops[int(i) + 1], half(fract(i)));
    }

    float hash(float2 p) {
        return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453);
    }

    float wave(float t, float period, float offset = 0.0) {
        return 0.5 + 0.5 * sin(2.0 * M_PI_F * (t / period + offset));
    }

    half3 auroraHue(float2 p, float t) {
        float x = wave(t, 10.0, atan2(p.y, p.x) * (0.5 / M_PI_F));
        half3 green = half3(0.2h, 1.0h, 0.55h), teal = half3(0.25h, 0.75h, 1.0h), violet = half3(0.68h, 0.36h, 1.0h);
        return x < 0.5 ? mix(green, teal, half(x * 2.0)) : mix(teal, violet, half(x * 2.0 - 1.0));
    }

    float scanline(float2 position) {
        return 0.9 + 0.1 * sin(position.y * M_PI_F / 1.5);
    }

    float glints(Surface s, float density, float t) {
        float2 g = s.uv * float2(48.0, 24.0);
        float2 cell = floor(g);
        float h = hash(cell);
        if (h > density) {
            return 0.0;
        }
        float2 d = fract(g) - 0.5 - (float2(hash(cell + 17.0), hash(cell + 31.0)) - 0.5) * 0.3;
        float size = 0.24, arm = max(0.03, 0.8 / (s.pixels * M_PI_F / 24.0));
        float core = pow(saturate(1.0 - length(d) / size), 3.0);
        float arms = saturate(1.0 - abs(d.x) / arm) * saturate(1.0 - abs(d.y) / (size * 1.6))
            + saturate(1.0 - abs(d.y) / arm) * saturate(1.0 - abs(d.x) / (size * 1.6));
        return (core + 0.5 * arms) * pow(wave(t, 3.0, h * 37.0), 4.0) * smoothstep(0.15, 0.5, s.n.z);
    }

    float corona(float2 p, float3 light, float t) {
        float r = length(p);
        float facing = dot(p / max(r, 1e-4), light.xy);
        return (0.55 + 0.45 * smoothstep(-0.4, 1.0, facing) + 0.9 * pow(saturate(facing), 40.0)) * (0.9 + 0.1 * sin(atan2(p.y, p.x) * 7.0 + 2.0 * M_PI_F * t / 20.0));
    }

    half3 variantSurface(int variant, half3 albedo, half3 lit, Surface s, float t) {
        float ndl = dot(s.n, s.light);
        float rim = 1.0 - s.n.z;
        half lum = luminance(lit);
        switch (variant) {
        case aurora: {
            float latitude = abs(cos(M_PI_F * s.uv.y));
            float band = smoothstep(0.8, 0.87, latitude) * (1.0 - smoothstep(0.93, 0.99, latitude));
            float rays = 0.5 + 0.5 * pow(wave(s.uv.x * 17.0 + 0.3 * sin(2.0 * M_PI_F * (s.uv.x * 3.0 + t / 15.0)), 1.0, t / 12.0), 2.0);
            half3 curtain = mix(half3(0.25h, 1.0h, 0.5h), half3(0.7h, 0.35h, 1.0h), half(smoothstep(0.84, 0.97, latitude)));
            return lit + curtain * half(band * rays * smoothstep(-0.15, 0.4, ndl) * 0.55)
                + auroraHue(s.p, t) * half(pow(rim, 3.0) * 0.6);
        }
        case frost: {
            half3 c = mix(lit, icy * (lum * 1.2h + 0.06h), 0.82h);
            c += icy * half(pow(rim, 2.5) * 0.75 * (0.35 + 0.65 * smoothstep(-0.3, 0.6, ndl)));
            return c + half3(0.9h, 0.96h, 1.0h) * half(glints(s, 0.08, t) * smoothstep(-0.05, 0.3, ndl) * 1.4);
        }
        case eclipse: {
            float edge = 1.0 - length(s.p);
            half3 warm = half3(1.0h, 0.93h, 0.8h);
            float ambient = 0.14 + 0.1 * smoothstep(0.2, 1.0, -dot(s.n.xy, s.light.xy));
            return albedo * half3(0.85h, 0.9h, 1.0h) * half(ambient)
                + warm * half((exp(-edge / 0.022) * 1.6 + exp(-edge / 0.15) * 0.18) * corona(s.p, s.light, t));
        }
        case infrared: {
            float sweep = 1.3 - 2.6 * fract(t / 4.0);
            float x = smoothstep(0.0, 0.8, float(lum)) + 0.12 * exp(-pow((s.p.y - sweep) * 7.0, 2.0));
            return ramp(thermalStops, x) * half(scanline(s.position));
        }
        case golden: {
            half3 c = ramp(goldStops, lum * 1.2);
            float nh = saturate(dot(s.n, normalize(s.light + float3(0.0, 0.0, 1.0))));
            c += half3(1.0h, 0.92h, 0.7h) * half(pow(nh, 24.0) * 0.18 + pow(nh, 300.0) * 0.4);
            c += half3(1.0h, 0.78h, 0.32h) * half(pow(rim, 3.0) * 0.55);
            float d = dot(s.p, float2(0.8, 0.6)) - mix(-1.7, 1.7, smoothstep(0.0, 0.55, fract(t / 8.0)));
            c += half3(1.0h, 0.9h, 0.62h) * half((exp(-d * d / 0.008) * 0.45 + exp(-pow(d + 0.18, 2.0) / 0.0008) * 0.3) * (0.3 + 0.7 * saturate(lum * 1.6h)) * s.n.z);
            return c + half3(1.0h, 0.95h, 0.75h) * half(glints(s, 0.035, t));
        }
        default:
            return lit;
        }
    }

    half4 variantHalo(int variant, float2 position, float2 p, float3 light, float t) {
        float r = length(p);
        float fall = saturate(1.0 - (r - 1.0) / haloWidth);
        float facing = dot(p / max(r, 1e-4), light.xy);
        half3 color;
        float alpha;
        switch (variant) {
        case aurora:
            color = auroraHue(p, t);
            alpha = pow(fall, 1.8) * 0.9;
            break;
        case frost:
            color = icy;
            alpha = pow(fall, 2.5) * 0.6 * (0.6 + 0.4 * smoothstep(-0.3, 0.6, facing));
            break;
        case eclipse: {
            float core = exp(-max(r - 1.0, 0.0) / 0.01), glow = pow(fall, 1.6) * 0.65;
            color = (half3(1.0h, 0.96h, 0.88h) * half(core) + half3(1.0h, 0.82h, 0.55h) * half(glow)) / half(max(core + glow, 1e-3));
            alpha = saturate(core + glow) * corona(p, light, t);
            break;
        }
        case infrared:
            color = ramp(thermalStops, 0.35 + 0.25 * smoothstep(-0.3, 0.7, facing)) * half(scanline(position));
            alpha = pow(fall, 2.0) * 0.75;
            break;
        case golden:
            color = half3(1.0h, 0.76h, 0.3h);
            alpha = pow(fall, 1.6) * (0.75 + 0.25 * wave(t, 5.0));
            break;
        default:
            return half4(0.0h);
        }
        return half4(color, 1.0h) * half(alpha);
    }

    half3 variantRing(int variant, half3 c, float2 p, float t) {
        half lum = luminance(c);
        switch (variant) {
        case aurora: return mix(c, auroraHue(p, t) * lum * 1.2h, 0.2h);
        case frost: return mix(c, icy * lum * 1.2h, 0.8h);
        case eclipse: return c * half3(0.3h, 0.25h, 0.22h);
        case infrared: return ramp(thermalStops, lum * 1.1h);
        case golden: return ramp(goldStops, lum * 1.1h);
        default: return c;
        }
    }
}

[[ stitchable ]] half4 planetSphere(
    float2 position, half4 color, float2 size, float radius, float pixelScale,
    texture2d<half> map, float rotation, float2 tilt, float3 light,
    half4 atmosphere, float atmosphereStrength, half4 tint, float tintAmount, float haze,
    half4 fill, float exposure, float variant, float time
) {
    float2 p = centered(position, size, radius);
    float r = length(p);
    float3 l = normalize(light);
    float facing = dot(p / max(r, 1e-4), l.xy);

    float glow = pow(saturate(1.0 - (r - 1.0) / haloWidth), 3.0) * atmosphereStrength * 0.5 * smoothstep(-0.3, 0.6, facing);
    half4 halo = half4(atmosphere.rgb, 1.0h) * half(r > 1.0 ? glow : 0.0);
    if (variant > 0.0) {
        halo = variantHalo(int(variant), position, p, l, time);
    }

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
    half3 albedo = c;
    c *= half(lit * (0.8 + 0.2 * n.z));
    c += atmosphere.rgb * half(pow(1.0 - n.z, 2.5) * atmosphereStrength * smoothstep(-0.25, 0.6, ndl));
    if (variant > 0.0) {
        c = variantSurface(int(variant), albedo, c, Surface { position, p, n, float2(u, v), l, radius * pixelScale }, time);
    }

    return half4(saturate(c), 1.0h) * half(edge) + halo * half(1.0 - edge);
}

[[ stitchable ]] half4 planetRings(
    float2 position, half4 color, float2 size, float radius, float pixelScale,
    texture2d<half> rings, float2 bounds, float2 tilt, float front, float variant, float time
) {
    float2 p = centered(position, size, radius);
    float2 q = roll(p, tilt.x);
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
    c = variantRing(int(variant), c, p, time);
    return half4(min(c * half(edge), alpha), alpha);
}

[[ stitchable ]] half4 planetVariant(
    float2 position, half4 color, float2 size, float radius, float pixelScale, float3 light, float variant, float time
) {
    float2 p = centered(position, size, radius);
    float r = length(p);
    float3 l = normalize(light);
    half4 halo = variantHalo(int(variant), position, p, l, time);
    float edge = 1.0 - smoothstep(1.0 - 1.5 / (radius * pixelScale), 1.0, r);
    if (edge <= 0.0) {
        return halo;
    }
    float3 n = float3(p, sqrt(saturate(1.0 - r * r)));
    float2 uv = float2(atan2(n.x, n.z) * (0.5 / M_PI_F) + 0.5, 0.5 - asin(clamp(n.y, -1.0, 1.0)) / M_PI_F);
    half3 c = color.rgb / max(color.a, 0.001h);
    c = variantSurface(int(variant), c, c, Surface { position, p, n, uv, l, radius * pixelScale }, time);
    return half4(saturate(c), 1.0h) * half(edge) + halo * half(1.0 - edge);
}
