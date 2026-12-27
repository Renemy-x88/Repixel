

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
uniform PRECISION cfloat2 OutputSize;
uniform PRECISION cfloat2 TextureSize;
uniform PRECISION cfloat2 InputSize;
uniform ctex2 Texture;

#define mTexture0 Texture

#ifdef PARAMETER_UNIFORM
uniform PRECISION cfloat uBlendSubpixel;
#else
#define uBlendSubpixel 1
#endif

VARYING cfloat2 vTexCoord;



void main()
{
   //
   cfloat2 texCoord = vTexCoord;
   cfloat2 texelSize = cfloat2(1.0 / TextureSize);
   //
   cfloat3 sourceColor = readTexture(mTexture0, texCoord).rgb;
   cfloat3 outputColor = cfloat3(0.0);
   
   // Именно здесь происходит разложение на субпиксели.
   //
   cint subpixelIndex = cint(mod(gl_FragCoord.x, 3.0));
   outputColor[subpixelIndex] = sourceColor[subpixelIndex];
   
   
   // При включении выполняется смешивание со следующим горизонтальным субпикселем.
   // Это компромисс, который частично решает проблему большой потери яркости.
   if (cint(round(uBlendSubpixel)) == 1) 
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


#endif






















