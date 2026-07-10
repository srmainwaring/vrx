#include <metal_stdlib>
using namespace metal;

struct VS_INPUT
{
  float4 position [[attribute(VES_POSITION)]];
  float2 uv0      [[attribute(VES_TEXTURE_COORDINATES0)]];
};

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
  float4x4 worldviewproj_matrix;
  float4x4 world_matrix;
  float3 camera_position_object_space;
  float t;
  //float tau;
  //float rescale;
  //float2 bumpScale;
  //float2 bumpSpeed;
  //float tileSize;
  //float gridSize;
  //float chopFactor;
};

// Sample the heightmap at a WORLD-space XY position. Using world
// coordinates (rather than model-space `vertex.xy`) is what lets us
// instance the same mesh as multiple tiles without each tile
// rendering the same wavefield patch — the FFT field is naturally
// periodic across world space.
float3 SampleDisplaced(
  float2 worldXY,
  float tileSize,
  float chopFactor,
  texture2d<float, access::sample> heightMap,
  sampler heightMapSampler)
{
  float2 uv = fract(worldXY / tileSize);
  float4 hd = heightMap.sample(heightMapSampler, uv);
  float2 dxy = chopFactor * hd.gb;
  return float3(worldXY + dxy, hd.r);
}

vertex PS_INPUT main_metal
(
  VS_INPUT input [[stage_in]]
  , texture2d<float, access::sample>  heightMap   [[texture(0)]]
  , sampler heightMapSampler  [[sampler(0)]]
  , constant Params &p [[buffer(PARAMETER_SLOT)]]
)
{
  PS_INPUT outVs;

  // TODO: replace hardcode values with params (uniforms)
  float tileSize = 256.0;
  float gridSize = 128.0;
  float chopFactor = 2.0;
  float rescale    = 0.5;
  float2 bumpScale{64.0, 64.0};
  float2 bumpSpeed{0.01, 0.01};

  float4 P = input.position.xyzw;
  float2 worldXY = (p.world_matrix * float4(input.position.xy, 0.0, 1.0)).xy;

  float3 disp = SampleDisplaced(worldXY,
      tileSize, chopFactor, heightMap, heightMapSampler);
  P.xy += disp.xy - worldXY;
  P.z += disp.z;

  float texel = tileSize / float(gridSize);
  float3 px = SampleDisplaced(worldXY + float2(texel, 0.0),
      tileSize, chopFactor, heightMap, heightMapSampler);
  float3 nx = SampleDisplaced(worldXY + float2(-texel, 0.0),
      tileSize, chopFactor, heightMap, heightMapSampler);
  float3 py = SampleDisplaced(worldXY + float2(0.0,  texel),
      tileSize, chopFactor, heightMap, heightMapSampler);
  float3 ny = SampleDisplaced(worldXY + float2(0.0, -texel),
      tileSize, chopFactor, heightMap, heightMapSampler);
  float3 dxv = (px - nx) * 0.5;
  float3 dyv = (py - ny) * 0.5;
  float3 N = normalize(cross(dxv, dyv));
  if (N.z < 0.0) N = -N;
  float3 T = normalize(dxv - dot(dxv, N) * N);
  if (length(T) < 1e-4) T = float3(1.0, 0.0, 0.0);
  float3 B = cross(N, T);
  outVs.B = B * rescale;
  outVs.T = T * rescale;
  outVs.N = N;

  outVs.gl_Position = p.worldviewproj_matrix * P;

  float bumpResolution = 16.0;
  outVs.bumpCoord = input.uv0.xy * bumpScale * bumpResolution + p.t * bumpSpeed;

  outVs.eyeVec = P.xyz - p.camera_position_object_space;

  outVs.baseXY = worldXY;

  return outVs;
}
