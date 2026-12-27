

#pragma parameter hPass1 "--- Проход 1 ---" 1.0 1.0 1.0 1.0
#pragma parameter uFilterPass1 "Фильтрация (NEAREST,LINEAR,CUBIC,MITCHELL,CATMULL)" 0.0 -1.0 3.0 1.0


#define cfloat2 vec2
#define cfloat3 vec3
#define cfloat4 vec4
#define cfloat float
#define cuint uint
#define cint int
#define ctex2 sampler2D
#define cmat4 mat4


#if defined(VERTEX)

#if __VERSION__ >= 130
#define VARYING out
#define ATTRIBUTE in
#else
#define VARYING varying
#define ATTRIBUTE attribute
#endif

#ifdef GL_ES
#define PRECISION mediump
#else
#define PRECISION
#endif

ATTRIBUTE cfloat4 VertexCoord;
ATTRIBUTE cfloat4 COLOR;
ATTRIBUTE cfloat4 TexCoord;

VARYING cfloat2 vTexCoord;

uniform cmat4 MVPMatrix;
uniform PRECISION cint FrameDirection;
uniform PRECISION cint FrameCount;
uniform PRECISION cfloat2 OutputSize;
uniform PRECISION cfloat2 TextureSize;
uniform PRECISION cfloat2 InputSize;

void main()
{
    gl_Position = MVPMatrix * VertexCoord;
    vTexCoord = TexCoord.xy;
}


#elif defined(FRAGMENT)

#ifdef GL_ES
#ifdef GL_FRAGMENT_PRECISION_HIGH
precision highp cfloat;
#else
precision mediump cfloat;
#endif
#define PRECISION mediump
#else
#define PRECISION
#endif

#if __VERSION__ >= 130
#define VARYING in
#define readTexture texture
out cfloat4 FragColor;
#else
#define VARYING varying
#define readTexture texture2D
#define FragColor gl_FragColor
#endif

uniform PRECISION cint FrameDirection;
uniform PRECISION cint FrameCount;
uniform PRECISION cfloat2 InputSize;
uniform PRECISION cfloat2 OutputSize;
uniform PRECISION cint Rotation;
uniform PRECISION cfloat2 TextureSize;
uniform ctex2 Texture;

#define mTexture0 Texture

#ifdef PARAMETER_UNIFORM
uniform PRECISION cfloat uFilterPass1;
#else
#define uFilterPass1 0
#endif

VARYING cfloat2 vTexCoord;


// Bilinear interpolation.
cfloat4 sampleBilinear(ctex2 sourceTexture, cfloat2 texCoord, cfloat2 texSize)
{
    texCoord = texCoord * texSize - 0.5;

    cfloat2 fraction = fract(texCoord);
    texCoord -= fraction;

    cfloat4 coord = (texCoord.xxyy + cfloat2(1.5, 0.5).xyxy) / texSize.xxyy;

    cfloat4 sample00 = readTexture(sourceTexture, coord.yz);
    cfloat4 sample10 = readTexture(sourceTexture, coord.xz);
    cfloat4 sample01 = readTexture(sourceTexture, coord.yw);
    cfloat4 sample11 = readTexture(sourceTexture, coord.xw);

    return mix(
        mix(sample01, sample11, fraction.x),
        mix(sample00, sample10, fraction.x),
        fraction.y
    );
}


// Cubic interpolation weights.
cfloat4 cubicWeights(cfloat value)
{
    cfloat4 n = cfloat4(1.0, 2.0, 3.0, 4.0) - value;
    cfloat4 s = n * n * n;

    cfloat x = s.x;
    cfloat y = s.y - 4.0 * s.x;
    cfloat z = s.z - 4.0 * s.y + 6.0 * s.x;
    cfloat w = 6.0 - x - y - z;

    return cfloat4(x, y, z, w);
}


// Bicubic interpolation (B-spline, 16-tap unrolled)
cfloat4 sampleBicubic(ctex2 sourceTexture, cfloat2 texCoord, cfloat2 texSize)
{
    cfloat2 invTexSize = 1.0 / texSize;

    cfloat2 coord = texCoord * texSize - 0.5;
    cfloat2 base = floor(coord);
    cfloat2 fraction = coord - base;

    cfloat4 wx = cubicWeights(fraction.x) / 6.0;
    cfloat4 wy = cubicWeights(fraction.y) / 6.0;

    cfloat2 tc0 = (base + cfloat2(-0.5, -0.5)) * invTexSize;
    cfloat2 tc1 = (base + cfloat2( 0.5, -0.5)) * invTexSize;
    cfloat2 tc2 = (base + cfloat2( 1.5, -0.5)) * invTexSize;
    cfloat2 tc3 = (base + cfloat2( 2.5, -0.5)) * invTexSize;

    cfloat2 dy = cfloat2(0.0, invTexSize.y);

    // 
    cfloat4 row0 = readTexture(sourceTexture, tc0) * wx.x +
                   readTexture(sourceTexture, tc1) * wx.y +
                   readTexture(sourceTexture, tc2) * wx.z +
                   readTexture(sourceTexture, tc3) * wx.w;

    // 
    cfloat4 row1 = readTexture(sourceTexture, tc0 + dy) * wx.x +
                   readTexture(sourceTexture, tc1 + dy) * wx.y +
                   readTexture(sourceTexture, tc2 + dy) * wx.z +
                   readTexture(sourceTexture, tc3 + dy) * wx.w;

    // 
    cfloat4 row2 = readTexture(sourceTexture, tc0 + dy * 2.0) * wx.x +
                   readTexture(sourceTexture, tc1 + dy * 2.0) * wx.y +
                   readTexture(sourceTexture, tc2 + dy * 2.0) * wx.z +
                   readTexture(sourceTexture, tc3 + dy * 2.0) * wx.w;

    // 
    cfloat4 row3 = readTexture(sourceTexture, tc0 + dy * 3.0) * wx.x +
                   readTexture(sourceTexture, tc1 + dy * 3.0) * wx.y +
                   readTexture(sourceTexture, tc2 + dy * 3.0) * wx.z +
                   readTexture(sourceTexture, tc3 + dy * 3.0) * wx.w;

    return row0 * wy.x + row1 * wy.y + row2 * wy.z + row3 * wy.w;
}


// Mitchell-Netravali reconstruction kernel (B = 1/3, C = 1/3).
cfloat mitchellNetravaliKernel(cfloat x)
{
    const cfloat B = 1.0 / 3.0;
    const cfloat C = 1.0 / 3.0;

    x = abs(x);

    cfloat x2 = x * x;
    cfloat x3 = x2 * x;

    if (x < 1.0) {
        return (
            (12.0 - 9.0 * B - 6.0 * C) * x3 +
            (-18.0 + 12.0 * B + 6.0 * C) * x2 +
            (6.0 - 2.0 * B)
        ) / 6.0;
    }

    if (x < 2.0) {
        return (
            (-B - 6.0 * C) * x3 +
            (6.0 * B + 30.0 * C) * x2 +
            (-12.0 * B - 48.0 * C) * x +
            (8.0 * B + 24.0 * C)
        ) / 6.0;
    }

    return 0.0;
}


// Bicubic interpolation using the Mitchell-Netravali kernel.
cfloat4 sampleMitchell(ctex2 sourceTexture, cfloat2 texCoord, cfloat2 texSize)
{
    cfloat2 invTexSize = 1.0 / texSize;

    // Convert normalized texture coordinates to pixel coordinates.
    cfloat2 coord = texCoord * texSize;
    cfloat2 base = floor(coord - 0.5);
    cfloat2 fraction = coord - (base + 0.5);

    cfloat4 colorSum = cfloat4(0.0);
    cfloat weightSum = 0.0;

    // Sample the 4x4 neighborhood.
    for (cint y = -1; y <= 2; y++) {
        for (cint x = -1; x <= 2; x++) {
            cfloat weightX = mitchellNetravaliKernel(cfloat(x) - fraction.x);
            cfloat weightY = mitchellNetravaliKernel(cfloat(y) - fraction.y);
            cfloat weight = weightX * weightY;

            cfloat2 samplePos = (base + cfloat2(cfloat(x), cfloat(y)) + 0.5) * invTexSize;
            colorSum += readTexture(sourceTexture, samplePos) * weight;
            weightSum += weight;
        }
    }

    return colorSum / weightSum;
}


// Catmull-Rom reconstruction kernel.
cfloat catmullRomKernel(cfloat x)
{
    x = abs(x);

    if (x <= 1.0) {
        return 1.0 - 2.0 * x * x + x * x * x;
    }

    if (x < 2.0) {
        return 4.0 - 8.0 * x + 5.0 * x * x - x * x * x;
    }

    return 0.0;
}


// Bicubic interpolation using the Catmull-Rom kernel.
cfloat4 sampleCatmullRom(ctex2 sourceTexture, cfloat2 texCoord, cfloat2 texSize)
{
    cfloat2 invTexSize = 1.0 / texSize;

    // Convert normalized texture coordinates to pixel coordinates.
    cfloat2 coord = texCoord * texSize;
    cfloat2 base = floor(coord - 0.5);
    cfloat2 fraction = coord - (base + 0.5);

    cfloat4 colorSum = cfloat4(0.0);
    cfloat weightSum = 0.0;

    // Sample the 4x4 neighborhood.
    for (cint y = -1; y <= 2; y++) {
        for (cint x = -1; x <= 2; x++) {
            cfloat weightX = catmullRomKernel(cfloat(x) - fraction.x);
            cfloat weightY = catmullRomKernel(cfloat(y) - fraction.y);
            cfloat weight = weightX * weightY;

            cfloat2 samplePos = (base + cfloat2(cfloat(x), cfloat(y)) + 0.5) * invTexSize;
            colorSum += readTexture(sourceTexture, samplePos) * weight;
            weightSum += weight;
        }
    }

    return colorSum / weightSum;
}


// 
//
void main()
{
   cfloat2 texCoord = vTexCoord;
   cfloat2 texSize = TextureSize.xy;

   // 
   cfloat4 color = cfloat4(0.6, 0.8, 0.4, 1.0);
    
    
   cint mode = cint(round(uFilterPass1));

   switch (mode) 
   {
      case -1: color = readTexture(mTexture0, texCoord); break;
      case  0: color = sampleBilinear(mTexture0, texCoord, texSize); break;
      case  1: color = sampleBicubic(mTexture0, texCoord, texSize); break;
      case  2: color = sampleMitchell(mTexture0, texCoord, texSize); break;
      case  3: color = sampleCatmullRom(mTexture0, texCoord, texSize); break;
      default: color = cfloat4(0.0); break;
   }

   FragColor = color;
   
}



#endif



