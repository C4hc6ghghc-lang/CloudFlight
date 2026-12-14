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
float3 atmosphere(float2 coord,float4 sun,float4 weather,float4 effects) {
    float t=sun.x, day=smoothstep(-.15f,.28f,sun.y), dusk=exp(-abs(sun.y)*8.f);
    float cloud=weather.x;
    float2 q=coord+float2(.003*sin(t*.64),.008*sin(t*.73)+.002*cos(t*1.13));
    float2 lightPos=float2(sun.z*.68,clamp(.06f-sun.y*1.15f,-1.5f,.26f));
    float d=length((q-lightPos)*float2(.744,1));
    float rim=exp(-abs(q.y-.06f)*4.8f);
    float3 zenith=mix(float3(.003,.012,.035),float3(.05,.29,.55),day);
    float3 haze=mix(float3(.07,.17,.28),float3(.65,.86,.98),day);
    float3 warm=float3(1,.42,.17)*dusk;
    float3 sky=mix(zenith,haze,rim)+warm*rim*.63;
    float clearSky=1.-cloud*.42;
    float star=hash21(floor(q*500));
    sky+=smoothstep(.9988f,1.f,star)*.46*(1.-day)*(1.-rim);
    sky+=float3(1.,.94,.79)*(.16/(.08+12.*d)+(1.-smoothstep(.022f,.032f,d))*1.4)*smoothstep(-.06f,.14f,sun.y)*clearSky;
    float2 moon=(q-float2(-sun.z*.44,-.39))*float2(.744,1);
    float lunar=(1.-smoothstep(.033f,.039f,length(moon)))*(1.-smoothstep(.028f,.036f,length(moon+float2(.017,.009)))*.07);
    float phase=1.-.91*(1.-smoothstep(.032f,.036f,length(moon+float2(.014,.007))));
    sky+=float3(.77,.87,1.)*(lunar*phase+.0018/(.014+dot(moon,moon)))*(1.-day)*(1.-cloud*.35);
    sky+=float3(.16,.39,.58)*exp(-abs(.06-q.y)*20.)*(1.-day);
    float wisps=noise2(q*float2(4.,23.)+float2(t*.006,0))+.5*noise2(q*float2(15,65)+float2(t*.018,0));
    sky+=smoothstep(.81f,1.35f,wisps)*float3(.18,.24,.3)*(.2+day)*(.25+cloud);
    float3 sunlit=mix(float3(.27,.43,.58),float3(1.,.99,.97),day)+warm*.62;
    float3 shadow=mix(float3(.017,.043,.091),float3(.31,.44,.59),day)*(.96-.28*cloud);
    if(q.y>-.025){
        float3 ray=normalize(float3(q.x,.06-q.y,1.28));
        float height=max(.012f,-ray.y);
        float3 origin=float3(weather.y,1.63,t*.014);
        float travel=.75/height;
        float3 sum=float3(0);
        float trans=1.;
        float stepSize=.057/height;
        float3 lightDir=normalize(float3(sun.z,.52+day,.27));
        for(int i=0;i<32;i++){
            float3 p=origin+ray*travel;
            float3 volumePoint=p*float3(2.7,2.1,2.7);
            float detail=vapor(volumePoint);
            float v=detail+.19*cloud-.535-.39*abs(p.y-.085)+.08*n3(volumePoint*11.);

            if(v>0.){
                float dens=min(1.f,v*4.5f);
                float occlusion=vapor(volumePoint+lightDir*.35);
                float shade=clamp(.19f+.86f*p.y+2.74f*(detail-occlusion)+.09f*n3(volumePoint*16.),0.f,1.f);
                float alpha=1.-exp(-dens*stepSize*8.5f);
                sum+=trans*alpha*mix(shadow,sunlit,shade);
                trans*=1.-alpha;
                if(trans<.008)break;
            }
            travel+=stepSize;
        }
        sum+=trans*shadow*.59;
        float fog=exp(-height*13.);
        sky=mix(sky,mix(sum,sky,fog),smoothstep(.03f,.16f,q.y));
    }
    // A tapered swept wing with independently moving flex, metal panel seams and winglet.
    // Distant intra-cloud light. Smooth pulse, no fast flashing.
    float thunder=effects.x*pow(saturate(cos(t*.27)),68.f)*.26;
    sky+=float3(.62,.71,.93)*thunder*exp(-abs(q.x+.22)*2.3);
    if(day<.85&&q.y>.11){
        float2 land=float2((q.x+.03)/(q.y-.05)+weather.y*.3,1./(q.y-.05)+t*.011);
        float road=abs(sin(land.x*8.+2.*sin(land.y*6.)));
        float city=noise2(land*4.)*noise2(land*2.+4.3);
        float lights=smoothstep(.72f,.93f,hash21(floor(land*210.)))*smoothstep(.22f,.56f,city);
        sky+=float3(1.,.65,.27)*(.3+.7*step(road,.07))*lights*(1.-day)*(1.-cloud)*smoothstep(.1f,.4f,q.y);
    }
    float2 w=q+float2(0,.018*sin(t*.74)+.004*sin(t*2.1));
    float u=(w.x+.53)/1.54;
    float sweep=.025+.255*u+.062*u*u+.035*sin(t*1.04)*(1-u)*(1-u);
    float width=.052+.49*max(0.f,u);
    float v=(w.y-sweep)/width;
    float3 metalLight=mix(float3(.15,.26,.4),float3(.70,.80,.88),day);
    if(u>=0.&&u<=1.&&v>0.&&v<1.){
        float seams=abs(fract(u*9.+.15*v)-.5);
        float flap=abs(v-.71);
        float3 wing=metalLight*(1.15-.43*v)+warm*.36;
        wing+=sunlit*(.2*exp(-v*24.)+.21*exp(-abs(u-.57+v*.18)*16.));
        wing*=1.-.33*(1.-smoothstep(0.f,.018f,seams))-.44*(1.-smoothstep(0.f,.009f,flap));
        float streak=exp(-abs(u-.37+.15*v-.012*sin(t)) * 27.);
        wing+=float3(.43,.61,.73)*streak*(.14+.5*pow(1.-v,4.f));
        wing+=float3(.25,.39,.54)*exp(-v*96.);
        wing+=.021*(noise2(float2(u*39.,v*11.))-.5);
        float panelLine=abs(v-.18);
        wing*=1.-.26*(1.-smoothstep(.001f,.008f,panelLine));
        wing*=.83+.17*smoothstep(0.f,.028f,1.-v);
        float rivet=length(float2(fract(u*114.)-.5,(v-.197)*52.));
        wing*=1.-.31*(1.-smoothstep(.045f,.11f,rivet));
        float gleam=.7+.3*cos(t*.71);
        wing+=float3(.38,.45,.58)*exp(-abs(u-.43-.16*sun.z+v*.21)*38.)*gleam;
        if(v>.91)wing*=.76;
        if(v>.93&&u>.25)wing+=float3(.11,.12,.14)*(1.-smoothstep(.93f,.96f,v));
        sky=wing;
    }
    float2 tip=w-float2(-.53,.025+.035*sin(t*1.04));
    if(tip.y<=.042&&tip.y>-.24&&abs(tip.x-.48*tip.y)<.022+.07*(tip.y+.24)){
        sky=metalLight*float3(.18,.34,.58)+.12*smoothstep(.018f,.02f,tip.x-.48*tip.y);
    }
    float r=length(tip);
    float3 navLight=effects.y>0?float3(.025,1,.46):float3(1,.03,.015);
    sky+=navLight*(.0019/(.002+r)+(1.-smoothstep(.006f,.013f,r)));
    sky+=float3(.62,.77,1.)*exp(-r*17.)*smoothstep(.93f,.99f,cos(t*4.6));
    if(weather.z>.05) {
        float2 rain=float2(q.x+.16*q.y,q.y)*float2(57,25)+float2(0,-t*4.);
        float a=hash21(floor(rain));
        sky+=(1.-smoothstep(.0f,.07f,abs(fract(rain.x)-.5)))*step(.96f,a)*.12;
        float2 drops=q*float2(23,30);
        float d1=hash21(floor(drops));
        float2 delta=fract(drops)-.5;
        float r1=length(delta);
        sky+=step(.87,d1)*exp(-abs(r1-.11)*41.)*max(0.f,delta.y)*1.23;
    }
    return sky;
}
fragment float4 windowMain(Screen in [[stage_in]],constant float4 *u [[buffer(0)]]) {
    float2 p=(in.uv-.5)*2;
    p.x*=u[0].w;
    float2 a=abs(p)/float2(.64,.86);
    float r=pow(pow(a.x,2.46f)+pow(a.y,2.46f),1.f/2.46f);
    float3 col;
    if(r<.90){
        float2 q=p/float2(.576,.774);
        q.x*=u[2].y;
        col=atmosphere(q,u[0],u[1],u[2]);
        col*=1.-.56*smoothstep(.76f,.91f,r);
        col+=float3(.08,.14,.2)*exp(-abs(q.x+q.y*.2+.78)*30.);
    }else{
        float glint=.52+.48*sin(atan2(p.y,p.x)*2.+u[0].x*.035);
        float bevel=.05*exp(-abs(r-.975)*12.)+.09*exp(-abs(r-1.014)*23.);
        bevel+=.61*exp(-abs(r-.946)*420.)+.21*exp(-abs(r-.912)*380.)+.38*exp(-abs(r-1.036)*260.);
        bevel+=.22*(1.-smoothstep(.95f,.998f,r))*smoothstep(.934f,.955f,r);
        float side=pow(max(0.f,abs(p.x)*1.4),3.f);
        float lip=exp(-abs(r-1.085)*21.)*(.045+.12*side)*(.25+.75*glint);
        float edge=exp(-abs(r-1.133)*164.)*.055;
        col=float3(.013,.021,.035)+float3(.57,.79,1.)*(bevel*(.22+glint)+lip+edge);
        col*=1.-.79*exp(-abs(r-1.055)*176.);
        if(u[1].w>.5){
            float ring=.90-.46*exp(-abs(r-.928)*34.)-.32*exp(-abs(r-1.052)*130.);
            ring+=bevel*.44-.16*glint+.09*side;
            col=float3(.92,.97,1.)*ring;
            col*=1.-.64*(1.-smoothstep(.902f,.916f,r));
        }
    }
    col+=float3((hash21(in.p.xy)-.5)/300.);
    float opacity=1.-smoothstep(1.075f,1.16f,r);
    return float4(saturate(col)*opacity,opacity);
}
