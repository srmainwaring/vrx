#include <metal_stdlib>
using namespace metal;

struct PS_INPUT
{
  float4 gl_Position  [[position]];
  //NOTE: mat3 not supported by Metal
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
  //float4 deepColor;
  //float4 shallowColor;
  //float fresnelPower;
  //float hdrMultiplier;
  //float roughness;
  //float chopFactor;
  //float tileSize;
  //float foamStrength;
  //float foamThreshold;
  //int useFoamMap;
};

fragment float4 main_metal
(
  PS_INPUT inPs [[stage_in]]
  , texturecube<float>  cubeMap           [[texture(3)]]
  , texture2d<float>    bumpMap           [[texture(4)]]
  //, texture2d<float>    heightMap         [[texture(5)]]
  , sampler             cubeMapSampler    [[sampler(3)]]
  , sampler             bumpMapSampler    [[sampler(4)]]
  //, sampler             heightMapSampler  [[sampler(5)]]
  , constant Params &p [[buffer(PARAMETER_SLOT)]]
)
{
  float4 deepColor{0.0, 0.05, 0.2, 1.0};
  float4 shallowColor{0.0, 0.1, 0.3, 1.0};
  float fresnelPower{5.0};
  float hdrMultiplier{0.4};
  float roughness{0.0};
  float chopFactor{1.0};
  float tileSize{256.0};
  float foamStrength{0.7};
  float foamThreshold{0.25};
  int useFoamMap{0};

  float4 bump = bumpMap.sample(bumpMapSampler, inPs.bumpCoord) * 2.0 - 1.0;
  float3 N = normalize(inPs.N * bump.xyz);

  float3 E = normalize(inPs.eyeVec);
  float3 R = reflect(E, N);
  R = float3(R.x, R.y, -R.z);  // gz-rendering cubemap Z flip

  float lodBias = roughness * 8.0;
  //float4 envColor = cubeMap.sample(cubeMapSampler, R, lodBias);
  float4 envColor = cubeMap.sample(cubeMapSampler, R);
  envColor.rgb *= (envColor.r + envColor.g + envColor.b) * hdrMultiplier;

  float facing = 1.0 - dot(-E, N);
  float waterEnvRatio = clamp(pow(facing, fresnelPower), 0.0, 1.0);

  float4 waterColor = mix(shallowColor, deepColor, facing);
  //float4 color = mix(waterColor, envColor, waterEnvRatio);
  float4 color = waterColor;

  return float4(color.xyz, 0.9);
  //return float4(0.0, 0.0, 0.8, 0.9);
}
