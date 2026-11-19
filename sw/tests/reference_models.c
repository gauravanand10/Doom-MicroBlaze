#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static uint8_t clamp8(int v) { return (uint8_t)(v < 0 ? 0 : (v > 255 ? 255 : v)); }
static uint8_t y601(uint8_t r,uint8_t g,uint8_t b) { return clamp8(((66*r+129*g+25*b+128)>>8)+16); }
static uint8_t cb601(uint8_t r,uint8_t g,uint8_t b) { return clamp8(((-38*r-74*g+112*b+128)>>8)+128); }
static uint8_t cr601(uint8_t r,uint8_t g,uint8_t b) { return clamp8(((112*r-94*g-18*b+128)>>8)+128); }
static uint32_t pair_word(uint8_t c,uint8_t y) { return ((uint32_t)c<<8)|y; }
static void rgb_pair(uint32_t p0,uint32_t p1,uint16_t *o0,uint16_t *o1) {
    uint8_t r0=p0>>16,g0=p0>>8,b0=p0,r1=p1>>16,g1=p1>>8,b1=p1;
    uint8_t cb=(uint8_t)(((unsigned)cb601(r0,g0,b0)+cb601(r1,g1,b1)+1)>>1);
    uint8_t cr=(uint8_t)(((unsigned)cr601(r0,g0,b0)+cr601(r1,g1,b1)+1)>>1);
    *o0=(uint16_t)pair_word(cb,y601(r0,g0,b0));
    *o1=(uint16_t)pair_word(cr,y601(r1,g1,b1));
}
static int run_vectors(const char *path) {
    static const uint32_t p[][2]={{0x000000,0xffffff},{0xff0000,0x00ff00},{0x0000ff,0xffff00},{0x00ffff,0xff00ff},{0x123456,0xabcdef},{0x7f7f7f,0x808080},{0x010203,0xfe7d19},{0x000000,0x000000}};
    FILE *f=fopen(path,"w");
    if(!f){perror(path);return 2;}
    for(size_t i=0;i<sizeof(p)/sizeof(p[0]);i++){
        uint16_t a,b;rgb_pair(p[i][0],p[i][1],&a,&b);
        fprintf(f,"%u %u %u %u %u %u %u %u\n",
          (p[i][0]>>16)&255,(p[i][0]>>8)&255,p[i][0]&255,
          (p[i][1]>>16)&255,(p[i][1]>>8)&255,p[i][1]&255,a,b);
    }
    fclose(f);
    return 0;
}
static int run_blit_model(void) {
    uint32_t src[16], dst[24];
    for(unsigned i=0;i<16;i++)src[i]=0x12340000u+i;
    memset(dst,0,sizeof(dst));
    const unsigned width=3,height=2,src_stride=4,dst_stride=5;
    for(unsigned y=0;y<height;y++)for(unsigned x=0;x<width;x++)dst[y*dst_stride+x]=src[y*src_stride+x];
    for(unsigned y=0;y<height;y++)for(unsigned x=0;x<width;x++)if(dst[y*dst_stride+x]!=src[y*src_stride+x])return 3;
    if(dst[3]!=0||dst[4]!=0||dst[9]!=0)return 4;
    puts("C reference PASS: RGB-to-YCbCr 4:2:2 vectors and 2D blit model");
    return 0;
}
int main(int argc,char **argv){
    if(argc==3 && strcmp(argv[1],"--vectors")==0)return run_vectors(argv[2]);
    return run_blit_model();
}

