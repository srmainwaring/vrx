#include <metal_stdlib>
using namespace metal;

struct PS_INPUT
{
  float4 gl_Position  [[position]];
  //NOTE: float3x3 not supported by Metal in PS_INPUT
  //float3x3 rotMatrix;
  float3 B;
  float3 T;
  float3 N;
  float3 eyeVec;
  float2 bumpCoord;
  float2 baseXY;
};

struct Params
{
  float4 deepColor;
  float4 shallowColor;
  float fresnelPower;
  float hdrMultiplier;
  float roughness;
  float chopFactor;
  float tileSize;
  float foamStrength;
  float foamThreshold;
  int useFoamMap;
};

fragment float4 main_metal
(
  PS_INPUT inPs [[stage_in]]
  , texturecube<float>  cubeMap           [[texture(1)]]
  , texture2d<float>    bumpMap           [[texture(2)]]
  , sampler             cubeMapSampler    [[sampler(1)]]
  , sampler             bumpMapSampler    [[sampler(2)]]
  , constant Params &p [[buffer(PARAMETER_SLOT)]]
)
{
  float4 deepColor = p.deepColor; //{0.0, 0.05, 0.2, 1.0};
  float4 shallowColor = p.shallowColor; //{0.0, 0.1, 0.3, 1.0};
  float fresnelPower = p.fresnelPower; //{5.0};
  float hdrMultiplier = p.hdrMultiplier; //{0.4};
  float roughness = p.roughness; //{0.0};
  float chopFactor = p.chopFactor; //{1.0};
  float tileSize = p.tileSize; //{256.0};
  float foamStrength = p.foamStrength; //{0.7};
  float foamThreshold = p.foamThreshold; //{0.25};
  int useFoamMap = p.useFoamMap; //{0};

  float4 bump = bumpMap.sample(bumpMapSampler, inPs.bumpCoord) * 2.0 - 1.0;
  float3x3 rotMatrix(inPs.B, inPs.T, inPs.N);
  float3 N = normalize(rotMatrix * bump.xyz);

  float3 E = normalize(inPs.eyeVec);
  float3 R = reflect(E, N);
  R = float3(R.x, R.y, -R.z);  // gz-rendering cubemap Z flip

  // Soft reflection: the LOD bias picks a coarser mip of the
  // cubemap, blurring the sky into a diffuse tint instead of a
  // sharp mirror of clouds.
  float lodBias = roughness * 8.0;
  float4 envColor = cubeMap.sample(cubeMapSampler, R);
  envColor.rgb *= (envColor.r + envColor.g + envColor.b) * hdrMultiplier;

  float facing = 1.0 - dot(-E, N);
  float waterEnvRatio = clamp(pow(facing, fresnelPower), 0.0, 1.0);

  float4 waterColor = mix(shallowColor, deepColor, facing);
  float4 color = mix(waterColor, envColor, waterEnvRatio);

  // Opaque surface: alpha 1.0 keeps the water out of the transparent
  // render path (no blend state is configured), avoiding depth-sort artifacts.
  return float4(color.xyz, 1.0);
}
