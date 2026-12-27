#version 450

#pragma parameter hPass2 "--- Проход 2 ---" 1.0 1.0 1.0 1.0
#pragma parameter uBlendSubpixel "Смешивание субпикселей " 1.0 0.0 1.0 1.0


#define cfloat2 vec2
#define cfloat3 vec3
#define cfloat4 vec4
#define cfloat float
#define cuint uint
#define cint int
#define ctex2 sampler2D
#define cmat4 mat4


layout(push_constant) uniform Push
{
    cfloat4 SourceSize;
    cfloat4 OriginalSize;
    cfloat4 OutputSize;
    cuint FrameCount;

    cfloat uBlendSubpixel;
} params;


layout(std140, set = 0, binding = 0) uniform UBO
{
    cmat4 MVP;
} global;


#pragma stage vertex
layout(location = 0) in cfloat4 Position;
layout(location = 1) in cfloat2 TexCoord;
layout(location = 0) out cfloat2 vTexCoord;

void main()
{
    gl_Position = global.MVP * Position;
    vTexCoord = TexCoord;
}


#pragma stage fragment
layout(location = 0) in cfloat2 vTexCoord;
layout(location = 0) out cfloat4 FragColor;
layout(set = 0, binding = 2) uniform ctex2 Source;

#define mTexture0 Source
#define readTexture texture


void main()
{
   //
   //
   cfloat2 texCoord = vTexCoord;
   cfloat2 texelSize = 1.0 / params.SourceSize.xy;

   cfloat3 sourceColor = readTexture(mTexture0, texCoord).rgb;
   cfloat3 outputColor = cfloat3(0.0);

   
   // Именно здесь происходит разложение на субпиксели.
   //
   cint subpixelIndex = cint(mod(gl_FragCoord.x, 3.0));
   outputColor[subpixelIndex] = sourceColor[subpixelIndex];

   

   // При включении выполняется смешивание со следующим горизонтальным субпикселем.
   // Это компромисс, который частично решает проблему большой потери яркости.
   if (cint(round(params.uBlendSubpixel)) == 1) 
   {
       // Чтение синего канала из левого пикселя, а красного канала из правого пикселя.
       cfloat leftBlue = readTexture(mTexture0, texCoord - texelSize * cfloat2(1.0, 0.0)).b;
       cfloat rightRed = readTexture(mTexture0, texCoord + texelSize * cfloat2(1.0, 0.0)).r;
   
       // Упорядочить исходные каналы по горизонтальному положению в пределах субпикселя.
       cfloat3 subpixelSamples[5];
       subpixelSamples[0] = cfloat3(0.0, 0.0, leftBlue);
       subpixelSamples[1] = cfloat3(sourceColor.r, 0.0, 0.0);
       subpixelSamples[2] = cfloat3(0.0, sourceColor.g, 0.0);
       subpixelSamples[3] = cfloat3(0.0, 0.0, sourceColor.b);
       subpixelSamples[4] = cfloat3(rightRed, 0.0, 0.0);
   
       outputColor += subpixelSamples[subpixelIndex + 2];
   }
   

   FragColor = cfloat4(outputColor, 1.0);
}
