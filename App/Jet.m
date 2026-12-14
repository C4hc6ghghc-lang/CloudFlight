#import "Jet.h"
#import "Glass.h"

#define V SCNVector3Make
static SCNNode *part(SCNNode *parent, SCNGeometry *geo, SCNVector3 position, UIColor *color) {
    SCNNode *n = [SCNNode nodeWithGeometry:geo];
    n.position = position;
    SCNMaterial *m = [SCNMaterial material];
    m.diffuse.contents = color;
    m.specular.contents = [White colorWithAlphaComponent:.42];
    m.shininess = .38;
    m.doubleSided = YES;
    geo.materials = @[m];
    [parent addChildNode:n];
    return n;
}

// Profiles run nose to tail. A ring's center can rise toward the tailcone.
typedef struct { float z, radius, y; } Ring;
static SCNGeometry *body(const Ring *profile, int count) {
    const int sides = 40;
    SCNVector3 vertices[count*sides], normals[count*sides];
    uint16_t indices[(count-1)*sides*6];
    int k = 0;
    for (int i=0;i<count;i++) {
        Ring r = profile[i], a = profile[MAX(0,i-1)], b = profile[MIN(count-1,i+1)];
        for (int j=0;j<sides;j++) {
            float t = j*2*M_PI/sides, x = cosf(t), y = sinf(t);
            int p = i*sides+j, q = i*sides+(j+1)%sides;
            vertices[p] = V(x*r.radius,r.y+y*r.radius,r.z);
            float z = (a.radius-b.radius+(a.y-b.y)*y)/(b.z-a.z);
            float length = sqrtf(1+z*z);
            normals[p] = V(x/length,y/length,z/length);
            if (!i) continue;
            indices[k++]=p-sides; indices[k++]=q-sides; indices[k++]=p;
            indices[k++]=q-sides; indices[k++]=q; indices[k++]=p;
        }
    }
    NSData *data = [NSData dataWithBytes:indices length:sizeof(indices)];
    return [SCNGeometry geometryWithSources:@[[SCNGeometrySource geometrySourceWithVertices:vertices count:count*sides],
        [SCNGeometrySource geometrySourceWithNormals:normals count:count*sides]]
        elements:@[[SCNGeometryElement geometryElementWithData:data primitiveType:SCNGeometryPrimitiveTypeTriangles primitiveCount:k/3 bytesPerIndex:2]]];
}
static SCNShape *foil(CGPoint *points,int count,CGFloat thickness) {
    UIBezierPath *path = [UIBezierPath bezierPath];
    [path moveToPoint:points[0]];
    for(int i=1;i<count;i++) [path addLineToPoint:points[i]];
    [path closePath];
    SCNShape *shape = [SCNShape shapeWithPath:path extrusionDepth:thickness];
    shape.chamferRadius = thickness*.25;
    return shape;
}
static void lamp(SCNNode *root,SCNLightType type,UIColor *color,SCNVector3 angles,CGFloat intensity) {
    SCNNode *n = [SCNNode node];
    n.light = [SCNLight light];
    n.light.type = type;
    n.light.color = color;
    n.light.intensity = intensity;
    n.eulerAngles = angles;
    [root addChildNode:n];
}

@implementation Jet {
    SCNNode *_bank,*_orbit,*_camera;
    float _yaw;
}
- (instancetype)initWithFrame:(CGRect)rect {
    if (!(self=[super initWithFrame:rect options:nil])) return nil;
    self.scene = [SCNScene scene];
    self.backgroundColor = UIColor.clearColor;
    self.scene.background.contents = UIColor.clearColor;
    self.antialiasingMode = SCNAntialiasingModeMultisampling4X;
    self.preferredFramesPerSecond = 30;
    SCNNode *root = self.scene.rootNode;
    _camera = [SCNNode node];
    _camera.camera = [SCNCamera camera];
    _camera.camera.fieldOfView = 30;
    _camera.camera.zNear = .1;
    _camera.position = V(0,0,16);
    [root addChildNode:_camera];
    self.pointOfView = _camera;
    lamp(root,SCNLightTypeAmbient,rgb(0xAEC9FF,1),V(0,0,0),550);
    lamp(root,SCNLightTypeDirectional,rgb(0xFFF5EC,1),V(-1.0,-.55,0),880);
    lamp(root,SCNLightTypeDirectional,rgb(0xFFAB79,1),V(-.25,2.25,0),1050);
    _bank = [SCNNode node];
    _orbit = [SCNNode node];
    [root addChildNode:_bank]; [_bank addChildNode:_orbit];
    _yaw=-.74;
    _orbit.eulerAngles = V(0,_yaw,0);
    _bank.eulerAngles = V(.42,0,-.04);
    UIColor *blue=rgb(0x1665DC,1), *dark=rgb(0x0A1C42,1), *silver=rgb(0xC8D3E6,1);
    Ring hull[]={{-5,.012,-.1},{-4.95,.14,-.09},{-4.83,.26,-.06},{-4.54,.405,0},{-4.2,.465,0},{-3.7,.48,0},{2.65,.48,0},{3.32,.43,.045},{4.16,.29,.14},{4.92,.085,.27},{5,.005,.28}};
    part(_orbit,body(hull,11),V(0,0,0),White);
    CGPoint fin[]={{-4.87,.23},{-4.65,1.93},{-4.17,1.93},{-3.12,.35}};
    part(_orbit,foil(fin,4,.115),V(0,0,0),blue).eulerAngles=V(0,M_PI_2,0);
    CGPoint slash[]={{-4.77,.79},{-4.72,1.14},{-3.81,1.32},{-3.67,1.09}};
    part(_orbit,foil(slash,4,.12),V(0,0,0),rgb(0x6DF1FF,1)).eulerAngles=V(0,M_PI_2,0);
    for (int s=-1;s<=1;s+=2) {
        CGPoint wing[]={{s*.32,-1.22},{s*4.95,1.31},{s*5,1.63},{s*1.56,1.06},{s*.32,.99}};
        SCNNode *w=part(_orbit,foil(wing,5,.105),V(0,-.23,0),White);
        w.eulerAngles=V(M_PI_2,0,s*.075);
        CGPoint tail[]={{s*.07,3.45},{s*1.83,4.54},{s*1.86,4.81},{s*.08,4.46}};
        part(_orbit,foil(tail,4,.08),V(0,.17,0),silver).eulerAngles=V(M_PI_2,0,s*.09);
        CGPoint tip[]={{-1.27,.14},{-1.71,.64},{-1.86,.64},{-1.62,.14}};
        part(_orbit,foil(tip,4,.06),V(s*4.97,0,0),blue).eulerAngles=V(0,M_PI_2,-s*.19);
        SCNNode *signal=part(_orbit,[SCNSphere sphereWithRadius:.05],V(s*4.96,.2,1.4),White);
        signal.geometry.firstMaterial.emission.contents = s>0?UIColor.greenColor:UIColor.redColor;
        Ring engine[]={{-.86,.24,0},{-.8,.32,0},{-.68,.34,0},{-.33,.325,0},{.21,.25,0},{.28,.215,0}};
        part(_orbit,body(engine,6),V(1.61*s,-.51,0),blue);
        part(_orbit,[SCNBox boxWithWidth:.12 height:.36 length:.77 chamferRadius:.055],V(1.61*s,-.28,-.12),silver);
        for (int i=0;i<2;i++) {
            CGFloat z=i?.28:-.85;
            part(_orbit,[SCNCylinder cylinderWithRadius:i?.211:.245 height:.04],V(1.61*s,-.51,z),dark).eulerAngles=V(M_PI_2,0,0);
            part(_orbit,[SCNTorus torusWithRingRadius:i?.208:.257 pipeRadius:.03],V(1.61*s,-.51,z),silver).eulerAngles=V(M_PI_2,0,0);
        }
        for(int j=0;j<39;j++) {
            if (j==2||j==18||j==36) continue;
            part(_orbit,[SCNBox boxWithWidth:.028 height:.09 length:.065 chamferRadius:.014],V(s*.47,.09,-3.65+.166*j),dark);
        }
        part(_orbit,[SCNSphere sphereWithRadius:.24],V(.28*s,.145,-4.51),dark).scale=V(.48,.34,1.1);
    }
    SCNNode *flattened=[_orbit flattenedClone];
    [_orbit removeFromParentNode];
    _orbit=flattened;
    [_bank addChildNode:_orbit];
    [self addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(pan:)]];
    [self addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(reset:)]];
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    float aspect=self.bounds.size.width/MAX(1,self.bounds.size.height);
    _camera.position=V(0,0,MAX(11.8,23.5/MAX(.5,aspect)));
}
- (void)pan:(UIPanGestureRecognizer *)g {
    _yaw += [g translationInView:self].x*.012;
    [g setTranslation:CGPointZero inView:self];
    _orbit.eulerAngles=V(0,_yaw,0);
}
- (void)reset:(id)sender {
    _yaw=-.74;
    [SCNTransaction begin]; [SCNTransaction setAnimationDuration:.36];
    _orbit.eulerAngles=V(0,_yaw,0); [SCNTransaction commit];
}
- (void)cruise:(BOOL)cruising animated:(BOOL)animated {
    [_bank removeAllActions];
    _bank.position=V(0,0,0);
    _bank.eulerAngles=V(.42,0,-.04);
    if (!animated || UIAccessibilityIsReduceMotionEnabled()) return;
    CGFloat duration=cruising?3.8:5.5, roll=cruising?.15:.065;
    SCNAction *a=[SCNAction group:@[[SCNAction moveByX:0 y:.25 z:0 duration:duration],[SCNAction rotateByX:-.06 y:0 z:roll duration:duration]]];
    a.timingMode=SCNActionTimingModeEaseInEaseOut;
    [_bank runAction:[SCNAction repeatActionForever:[SCNAction sequence:@[a,a.reversedAction]]]];
}
@end
