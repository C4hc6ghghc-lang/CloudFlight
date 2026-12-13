#include <metal_stdlib>
using namespace metal;
struct Screen { float4 p [[position]]; float2 uv; };
vertex Screen vertexMain(uint index [[vertex_id]]) {
    float2 uv = float2((index<<1)&2,index&2);
    return {float4(2*uv.x-1,1-2*uv.y,0,1),uv};
}
float hash21(float2 p) {
    float3 q=fract(float3(p.xyx)*float3(.1031,.1030,.0973));
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float noise2(float2 p) {
    float2 i=floor(p),u=fract(p);
    u=u*u*(3.f-2.f*u);
    return mix(mix(hash21(i),hash21(i+float2(1,0)),u.x),
               mix(hash21(i+float2(0,1)),hash21(i+1),u.x),u.y);
}
float n3(float3 p){
    float k=floor(p.z);
    float2 xy=p.xy+k*float2(13,29);
    return mix(noise2(xy),noise2(xy+float2(13,29)),smoothstep(0.f,1.f,fract(p.z)));
}
float vapor(float3 p){
    float v=.52*n3(p);
    p=p.yzx*2.09+7.52; v+=.255*n3(p);
    p=p.zxy*2.04+18.76; v+=.135*n3(p);
    p=p.zxy*2.07+3.59; v+=.063*n3(p);
    return v+.027*n3(p*2.14);
}
float3 atmosphere(float2 coord,float4 sun,float4 weather) {
    float t=sun.x, day=smoothstep(-.15f,.28f,sun.y), dusk=exp(-abs(sun.y)*8.f);
    float cloud=weather.x;
    float2 q=coord+float2(.003*sin(t*.64),.008*sin(t*.73)+.002*cos(t*1.13));
    float2 lightPos=float2(sun.z*.68,clamp(.06f-sun.y*1.15f,-1.5f,.26f));
    float d=distance(q,lightPos);
    float rim=exp(-abs(q.y-.06f)*4.8f);
    float3 zenith=mix(float3(.003,.012,.035),float3(.05,.29,.55),day);
    float3 haze=mix(float3(.07,.17,.28),float3(.65,.86,.98),day);
    float3 warm=float3(1,.42,.17)*dusk;
    float3 sky=mix(zenith,haze,rim)+warm*rim*.63;
    float clearSky=1.-cloud*.42;
    float star=hash21(floor(q*500));
    sky+=smoothstep(.9988f,1.f,star)*.46*(1.-day)*(1.-rim);
    sky+=float3(1.,.94,.79)*(.16/(.08+12.*d)+smoothstep(.032f,.022f,d)*1.4)*smoothstep(-.06f,.14f,sun.y)*clearSky;
    float2 moon=q-float2(-sun.z*.44,-.39);
    sky+=float3(.64,.81,1.)*(smoothstep(.039f,.034f,length(moon))*.75+.0018/(.02+dot(moon,moon)))*(1.-day);
    float wisps=noise2(q*float2(4.,23.)+float2(t*.006,0))+.5*noise2(q*float2(15,65)+float2(t*.018,0));
    sky+=smoothstep(.81f,1.35f,wisps)*float3(.18,.24,.3)*(.2+day)*(.25+cloud);
    float3 sunlit=mix(float3(.27,.43,.58),float3(1.,.99,.97),day)+warm*.62;
    float3 shadow=mix(float3(.017,.043,.091),float3(.31,.44,.59),day)*(.96-.28*cloud);
    if(q.y>-.025){
        float3 ray=normalize(float3(q.x,.06-q.y,1.28));
        float height=max(.012f,-ray.y);
        float3 origin=float3(t*(.035+weather.y*.001),1.36,t*.014);
        float travel=.47/height;
        float3 sum=float3(0);
        float trans=1.;
        float stepSize=.077/height;
        float3 lightDir=normalize(float3(sun.z,.52+day,.27));
        for(int i=0;i<27;i++){
            float3 p=origin+ray*travel;
            float v=vapor(p*float3(1,1.3,1))+.24*cloud-.49-.43*abs(p.y-.08);
            if(v>0.){
                float dens=min(1.f,v*4.5f);
                float shade=clamp(.49f+.66f*p.y+1.45f*(vapor(p)-vapor(p+lightDir*.18)),0.f,1.f);
                float alpha=1.-exp(-dens*stepSize*8.5f);
                sum+=trans*alpha*mix(shadow,sunlit,shade);
                trans*=1.-alpha;
                if(trans<.008)break;
            }
            travel+=stepSize;
        }
        sum+=trans*shadow*.59;
        float fog=exp(-height*12.);
        sky=mix(sky,mix(sum,sky,fog),smoothstep(.03f,.16f,q.y));
    }
    // A tapered swept wing with independently moving flex, metal panel seams and winglet.
    float2 w=q+float2(0,.018*sin(t*.74)+.004*sin(t*2.1));
    float u=(w.x+.53)/1.54;
    float sweep=.025+.32*u+.035*sin(t*1.04)*(1-u)*(1-u);
    float width=.052+.49*max(0.f,u);
    float v=(w.y-sweep)/width;
    float3 metalLight=mix(float3(.15,.26,.4),float3(.70,.80,.88),day);
    if(u>=0.&&u<=1.&&v>0.&&v<1.){
        float seams=abs(fract(u*9.+.15*v)-.5);
        float flap=abs(v-.71);
        float3 wing=metalLight*(1.15-.43*v)+warm*.36;
        wing+=sunlit*(.2*exp(-v*24.)+.21*exp(-abs(u-.57+v*.18)*16.));
        wing*=1.-.33*smoothstep(.018f,0.f,seams)-.44*smoothstep(.009f,0.f,flap);
        wing*=.83+.17*smoothstep(0.f,.028f,1.-v);
        if(v>.91)wing*=.76;
        sky=wing;
    }
    float2 tip=w-float2(-.53,.025+.035*sin(t*1.04));
    if(tip.y<=.042&&tip.y>-.24&&abs(tip.x-.48*tip.y)<.022+.07*(tip.y+.24)){
        sky=metalLight*float3(.18,.34,.58)+.12*smoothstep(.018f,.02f,tip.x-.48*tip.y);
    }
    float r=length(tip);
    sky+=float3(1,.03,.015)*(.0019/(.002+r)+smoothstep(.013f,.006f,r));
    sky+=float3(.62,.77,1.)*exp(-r*17.)*smoothstep(.93f,.99f,cos(t*4.6));
    if(weather.z>.05) {
        float2 rain=q*float2(44,8)+float2(0,-t*3.);
        float a=hash21(floor(rain));
        sky+=smoothstep(.06f,0.f,abs(fract(rain.x)-.5))*step(.92f,a)*.23;
    }
    return sky;
}
fragment float4 windowMain(Screen in [[stage_in]],constant float4 *u [[buffer(0)]]) {
    float2 p=(in.uv-.5)*2;
    p.x*=u[0].w;
    float2 a=abs(p)/float2(.68,.91);
    float r=pow(pow(a.x,2.46f)+pow(a.y,2.46f),1.f/2.46f);
    float3 col;
    if(r<.90){
        float2 q=p/float2(.61,.82);
        col=atmosphere(q,u[0],u[1]);
        col*=1.-.56*smoothstep(.76f,.91f,r);
        col+=float3(.08,.14,.2)*exp(-abs(q.x+q.y*.2+.78)*30.);
    }else{
        float glint=.52+.48*sin(atan2(p.y,p.x)*2.+u[0].x*.035);
        float bevel=.05*exp(-abs(r-.975)*12.)+.09*exp(-abs(r-1.014)*23.);
        bevel+=.61*exp(-abs(r-.946)*420.)+.21*exp(-abs(r-.912)*380.)+.38*exp(-abs(r-1.036)*260.);
        bevel+=.22*smoothstep(.998f,.95f,r)*smoothstep(.934f,.955f,r);
        col=float3(.013,.021,.035)+float3(.57,.79,1.)*bevel*(.22+glint);
    }
    col+=float3((hash21(in.p.xy)-.5)/300.);
    return float4(col,1);
}
