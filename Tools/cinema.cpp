// CloudFlight offline rasterizer. Metres, +Z along the centreline, +Y up.
// c++ -O3 -ffast-math -std=c++17 cinema.cpp -o cinema
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <vector>
#include <algorithm>
#include <cstdint>
using namespace std;
constexpr int W=2160,H=3840;
struct V {
 float x,y,z;
 V operator+(V b)const{return{x+b.x,y+b.y,z+b.z};}
 V operator-(V b)const{return{x-b.x,y-b.y,z-b.z};}
 V operator*(float t)const{return{x*t,y*t,z*t};}
};
struct Pixel{uint8_t r,g,b;};
Pixel frame[H][W]; float depth[H][W];
float sat(float x){return min(1.f,max(0.f,x));}
float ease(float x){x=sat(x);return x*x*(3-2*x);}
uint8_t byteval(float x){return min(255.f,max(0.f,x));}
Pixel color(V v){return {byteval(v.x),byteval(v.y),byteval(v.z)};}
V silver={176,202,233},steel={82,106,145},blue={22,74,144},ice={93,213,255},navy={9,17,34},white={255,255,255},red={252,40,26};
float horizon,focal,alt,camX,camY,dist,pitch,bank,ground,gear;
V project(V p) {
 float s=focal/p.z;
 return {W*.5f+(p.x-camX)*s,horizon-(p.y-camY)*s,p.z};
}
V plane(V a) {
 float y=a.y*cosf(bank)+a.x*sinf(bank);
 return project({a.x*cosf(bank)-a.y*sinf(bank),alt+y*cosf(pitch)+(a.z+2)*sinf(pitch),dist+a.z*cosf(pitch)-y*sinf(pitch)});
}
void glow(V p,float radius,V c,float intensity=1) {
 int r=min(110.f,radius*6);
 for(int y=max(0,(int)p.y-r);y<min(H,(int)p.y+r+1);y++)
 for(int x=max(0,(int)p.x-r);x<min(W,(int)p.x+r+1);x++){
   float dx=(p.x-x)/radius,dy=(p.y-y)/radius;
   float d=dx*dx+dy*dy;
   float k=intensity*(.95f/(1+d)-.025f+max(0.f,1.45f-d*1.65f));
   Pixel &q=frame[y][x]; q=color(V{float(q.r),float(q.g),float(q.b)}+c*k);
 }
}
void tri(V a,V b,V c,V ca,V cb,V cc) {
 V u=b-a,v=c-a; float den=u.x*v.y-u.y*v.x;
 if(fabsf(den)<.001f)return;
 int l=max(0,(int)min({a.x,b.x,c.x})),r=min(W-1,(int)max({a.x,b.x,c.x}));
 for(int y=max(0,(int)min({a.y,b.y,c.y}));y<=min(H-1,(int)max({a.y,b.y,c.y}));y++)
 for(int x=l;x<=r;x++){
  float j=((x-a.x)*v.y-(y-a.y)*v.x)/den,k=((y-a.y)*u.x-(x-a.x)*u.y)/den,i=1-j-k;
  if(i<-.0001||j<-.0001||k<-.0001)continue;
  float z=a.z*i+b.z*j+c.z*k;
  if(z<=depth[y][x]){depth[y][x]=z;frame[y][x]=color(ca*i+cb*j+cc*k);}
 }
}
void panel(V a,V b,V c,V d,V col,V end){
 a=plane(a);b=plane(b);c=plane(c);d=plane(d);
 tri(a,b,c,col,col,end);tri(a,c,d,col,end,end);
}
struct Ring {float z,r,y;};
void lathe(V o,vector<Ring> profile,V base) {
 for(unsigned k=1;k<profile.size();k++){
   auto a=profile[k-1],b=profile[k];
   V prevA={},prevB={},last={};
   for(int j=0;j<=64;j++){
     float x=cosf(j*.09817477f),y=sinf(j*.09817477f);
     V p=plane(o+V{a.r*x,a.y+a.r*y,a.z}),q=plane(o+V{b.r*x,b.y+b.r*y,b.z});
     float d=max(0.f,y*.71f-x*.68f),rim=max(0.f,x*.95f+y*.28f);
     float spec=.48f*powf(d,49)+.25f*powf(rim,18);
     V s=base*(.22f+.67f*d+.22f*rim+.09f*y)+ice*spec;
     if(j){tri(prevA,p,q,last,s,s);tri(prevA,prevB,q,last,last,s);}
     prevA=p;prevB=q;last=s;
   }
 }
}
void aircraft(float t){
 lathe({0,0,0},{{-19,.04,.98},{-18.65,.27,.94},{-17,.58,.78},{-14,1.2,.46},{-10,1.81,.1},{-7,1.97,0},{11,1.97,0},{14,1.89,0},{16,1.56,-.16},{17.9,.92,-.51},{18.7,.04,-.62}},silver);
 for(float s:{-1.f,1.f}){
   panel({s*1,-.38,5},{s*1,-.52,-3},{s*6,-.37,-3.7},{s*6,-.2,2},silver,steel);
   panel({s*6,-.2,2},{s*6,-.37,-3.7},{s*17.5f,1,-6.65},{s*17.5f,1.06,-5.5},steel,silver);
   panel({s*1,-.55,-2.5},{s*1,-.78,-3.65},{s*6,-.63,-4.33},{s*6,-.38,-3.11},steel,navy);
   panel({s*6,-.39,-3.15},{s*6,-.64,-4.3},{s*14,.51,-6.4},{s*14,.57,-5.45},steel,blue);
   for(float v:{4.f,7.4f,10.6f,13.f})lathe({s*v,(v-6)*.115f-.6f,-3.1f-.27f*(v-4)},{{-1.35,.01,-.07},{-.4,.137,0},{1,.155,0}},steel);
   panel({s*17.5f,1,-6.65},{s*17.5f,1,-5.5},{s*18.2f,3.05,-6.56},{s*18.2f,3,-7.1},blue,ice);
   panel({s*.21f,.72,-17.5},{s*.21f,.78,-13},{s*6.92f,1.78,-17.13},{s*6.9f,1.71,-18.28},steel,silver);
   panel({s*.08f,1,-17.38},{s*.09f,1,-10},{s*.049f,6.95,-15.8},{s*.05f,6.95,-17.5},navy,blue);
   panel({s*.105f,2.5,-17.39},{s*.113f,2.52,-11.8},{s*.09f,5.75,-15},{s*.089f,4,-17.46},blue,ice);
   lathe({s*5.8f,-1.74,2},{{-2.5,.63,0},{-1,.95,0},{-.8,1.21,0},{1.94,1.27,0},{2.24,1.17,0}},blue);
   lathe({s*5.8f,-1.74,2},{{-2.55,.01,0},{-2.54,.68,0},{-1.53,.86,0}},steel);
   lathe({s*5.8f,-1.74,2},{{-2.59,0,0},{-2.58,.61,0}},navy);
   if(gear>0){
     float x=s*(2.65f+.8f*gear),y=-1.48f-2.29f*gear;
     panel({x-.11f,y,-2},{x+.11f,y,-2},{s*3.48f+.13f,-.3,-2},{s*3.48f-.13f,-.3,-2},steel,silver);
     for(float side:{-.28f,.28f})for(int j=0;j<16;j++){
       float a=j*.392699f,b=a+.392699f;
       panel({x+side-.21f,y+.53f*sinf(a),-2+.53f*cosf(a)},{x+side+.21f,y+.53f*sinf(a),-2+.53f*cosf(a)},
       {x+side+.21f,y+.53f*sinf(b),-2+.53f*cosf(b)},{x+side-.21f,y+.53f*sinf(b),-2+.53f*cosf(b)},navy,navy);
     }
   }
   glow(plane({s*18.18f,3,-7}),7,s<0?red:V{8,255,177},1.5);
   if(fmod(t,1.23)<.046)glow(plane({s*18.18f,3,-7}),17,white);
 }
 glow(plane({0,.98,-19}),4,white);
 if(fmod(t+.48,1.1)<.13)glow(plane({0,2.08,-.12}),17,red,1.95);
}
static uint32_t seed=42;
float noise(){seed=seed*1664525+1013904223;return (seed>>8)/16777216.f;}
void runway(float time,bool landing){
 float phase=time/4;
 float turn=landing?1-ease((time-1.95)/1.6):ease((time-.32)/1.92);
 pitch=turn*(landing?.081:.195);
 float airborne=landing?max(0.f,2.19f-time):max(0.f,time-1.22f);
 float lift=landing?airborne*5.9:airborne*airborne*2.75;
 alt=4.3+lift;
 gear=landing?1:1-ease((time-2.58)/1.54);
 bank=.019*sinf(time*3)*sat(lift/6);
 dist=landing?75-9*phase:65+phase*12;
 camX=(landing?-1:1)*(2.7-2*phase);
 camY=12+lift*.57+2*sinf(phase*3.14f);
 ground=landing?time*78-time*time*1.7:time*73+time*time*1.54;
 focal=2800;horizon=H*.52f-focal*(camY-alt)/dist;
 seed=42;
 for(int y=0;y<H;y++){
   fill_n(depth[y],W,100000.f);
   if(y<=horizon){
     float d=(horizon-y)/1550.f;
     V c=V{4,9,22}+V{56,104,151}*expf(-d*3)+V{93,49,15}*expf(-d*18);
     fill_n(frame[y],W,color(c));
   }else{
     float z=camY*focal/(y-horizon),scale=z/focal;
     float fog=sat((z-60)/950),line=fmodf(z+ground,48);
     float ty=(z-dist)/19;
     float shadow=expf(-ty*ty*3.2f)*.62f*expf(-lift*.1);
     float tone=3.6f*sinf((z+ground)*1.66f)*sat(45/z);
     V mist=V{115,142,168}*fog;
     for(int x=0;x<W;x++){
       float u=abs(camX+(x-W*.5f)*scale);
       float value=u>24?6.f:18.f+tone+1.3f*cosf(u*4+tone)+3.5f*expf(-u*.32f);
       if((u<.24&&line<26)||(u>22.1&&u<22.52)||(u>8&&u<10&&line<18&&fmodf(z+ground,192)<22))value=96;
       value*=(1-fog)*(1-shadow*sat(1-u*u*.009f));
       frame[y][x]=color(mist+V{.85f,1.1f,1.54f}*value);
     }
   }
 }
 for(int i=0;i<350;i++){
   V p={noise()*W,horizon-noise()*H*.6f,0};glow(p,noise()*1.5f+.25f,white,.48*noise());
 }
 for(int i=0;i<480;i++){
   float x=noise()*1200-600,z=810+noise()*500-ground;
   float h=(2+noise()*noise()*34)*sat((abs(x)-25)/100);
   if(abs(x)<25)continue;
   V p=project({x,h,z}),q=project({x+4+noise()*15,0,z});
   int a=max(0,(int)p.x),b=min(W,(int)q.x);
   if(a>=b)continue;
   Pixel wall=color(V{30,49,77}+V{23,24,25}*noise());
   for(int y=max(0,(int)p.y);y<min(H,(int)q.y);y++){
     fill(frame[y]+a,frame[y]+b,wall);
     if((y-(int)p.y)%11==4)for(int l=a+2;l<b;l+=6)if(noise()>.42)glow({float(l),float(y),0},1.26,ice,.31);
   }
   if(h>20)glow(p,2,red,1);
 }
 for(int i=0;i<3900;i++){
    float x=noise()*1760-880,z=490+noise()*1900;
    float h=noise()*2.4;
    if(abs(x)<27)continue;
    V p=project({x,h,z-fmodf(ground,500)});
    if(p.x>=0&&p.x<W&&p.y>0&&p.y<H)
      glow(p,noise()*1.65f+.49f,noise()>.65?V{255,184,107}:ice,.66f);
 }
 for(int i=1;i<195;i++){
   float z=i*15-ground;
   if(z<4)continue;
   for(float v:{-1.f,1.f}){
      if(!(i%2))glow(project({v*23,.2f,z}),max(1.3f,510/z),white);
      for(float a:{46.f,69.f,104.f})glow(project({v*a,.25f,z}),max(1.f,370/z),V{16,93,255});
   }
   glow(project({.01,.12,z}),max(1.6f,295/z),V{245,244,221},.93);
 }
 aircraft(time);
}
int main(int argc,char**argv){
 if(argc<2)return 1;
 int begin=argc>2?atoi(argv[2]):0,end=argc>3?atoi(argv[3]):480;
 for(int i=begin;i<end;i++){
   runway(i/120.f,atoi(argv[1]));
   fwrite(frame,sizeof(frame),1,stdout);
 }
}
