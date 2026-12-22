// Ciel peint (cumulus façon dessin animé) en panorama 2048 x 1024, une image par carte.
// gcc -O3 -march=native -ffast-math -fopenmp sky.c -lm ; ./sky <fete|port|arena> sortie.ppm
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
typedef struct { float x, y, z; } V;
static V v(float x, float y, float z) { V r = {x,y,z}; return r; }
static V mix(V a, V b, float t) { t = t<0?0:t>1?1:t; return v(a.x+(b.x-a.x)*t, a.y+(b.y-a.y)*t, a.z+(b.z-a.z)*t); }
static float ss(float a, float b, float x) { x = (x-a)/(b-a); x = x<0?0:x>1?1:x; return x*x*(3-2*x); }
static unsigned hs(int x, int y) { unsigned h = x*374761393u + y*668265263u; h = (h^(h>>13))*1274126177u; return h^(h>>16); }
static float rnd(int x, int y) { return (hs(x,y)&0xffff)/65535.f; }
static float vn(float x, float y, int per) {
	int i = floorf(x), j = floorf(y); float f = x-i, g = y-j; f = f*f*(3-2*f); g = g*g*(3-2*g);
	#define W(a) (per ? (((a)%per)+per)%per : (a))
	float a = rnd(W(i),j), b = rnd(W(i+1),j), c = rnd(W(i),j+1), d = rnd(W(i+1),j+1);
	return a+(b-a)*f+(c-a)*g+(a-b-c+d)*f*g;
}
static float fbm(float x, float y, int per, int o) { float s = 0, a = .5f, n = 0; for (int i = 0; i < o; i++) { s += a*vn(x,y+i*17,per); n += a; a *= .5f; x *= 2; y *= 2; per *= 2; } return s/n; }
#define MAXS 90
typedef struct { float az, el, w, depth; int n; float x[MAXS], y[MAXS], z[MAXS], r[MAXS]; float base, top; } Cloud;
int main(int c, char **a) {
	int W = 2048, H = 1024; int fete = !strcmp(a[1],"fete"), port = !strcmp(a[1],"port");
	V zen, mid, hor, gnd, sunc, lit, mdl, shd; float saz, sel; int NC;
	if (fete) { zen = v(.10,.13,.40); mid = v(.42,.27,.55); hor = v(1.0,.55,.32); gnd = v(.40,.24,.30); sunc = v(1,.82,.5);
		lit = v(1.0,.72,.50); mdl = v(.86,.45,.47); shd = v(.42,.27,.50); NC = 40; }
	else if (port) { zen = v(.09,.33,.78); mid = v(.26,.56,.93); hor = v(.80,.92,1.0); gnd = v(.25,.5,.62); sunc = v(1,.97,.85);
		lit = v(1,1,.98); mdl = v(.86,.92,.98); shd = v(.60,.72,.88); NC = 38; }
	else { zen = v(.05,.07,.2); mid = v(.13,.17,.42); hor = v(.42,.45,.8); gnd = v(.08,.09,.18); sunc = v(.8,.85,1);
		lit = v(.55,.6,.95); mdl = v(.32,.36,.7); shd = v(.17,.2,.45); NC = 26; }
	saz = atof(a[3]); sel = atof(a[4]); // radians, 0 = -Z, vers +X
	srand(fete ? 11 : port ? 5 : 3);
	#define R() (rand()/(float)RAND_MAX)
	Cloud *C = calloc(NC, sizeof(Cloud));
	for (int i = 0; i < NC; i++) {
		Cloud *k = &C[i]; float t = (float)i/NC; // du plus loin (bas, petit) au plus proche
		k->az = (i*2.399963f) + R()*.5f; k->w = .16f + .30f*t*(.5f+R()); k->el = .035f + .50f*t*t*(.6f+.6f*R()) + .03f*R();
		k->n = 34 + R()*50; float tall = .35f + .5f*R();
		for (int j = 0; j < k->n; j++) {
			float u = (R()+R())-1; float hmax = tall*(1-u*u)*(.55f+.45f*sinf(u*7+i)); float h = R()*hmax;
			float r = (.10f + .17f*R())*(1-.45f*fabsf(u))*(1.15f-.5f*h/tall);
			k->x[j] = u*k->w; k->y[j] = (h*.62f)*k->w; k->r[j] = r*k->w; k->z[j] = (R()-.5f)*.35f*k->w;
		}
	}
	unsigned char *o = malloc(W*H*3);
	#pragma omp parallel for schedule(dynamic,8)
	for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
		float az = (x+.5f)/W*6.2831853f, el = (.5f-(y+.5f)/H)*3.14159265f; // az : 0 = bord gauche
		V col; float e = el/1.5708f;
		if (e >= 0) { col = mix(hor, mid, ss(0,.28f,e)); col = mix(col, zen, ss(.16f,.8f,e)); } else col = mix(hor, gnd, ss(0,-.10f,e)*0+ss(0,.12f,-e));
		float da = remainderf(az-saz, 6.2831853f); float cs = sinf(el)*sinf(sel)+cosf(el)*cosf(sel)*cosf(da); float an = acosf(cs>1?1:cs<-1?-1:cs);
		float gl = expf(-an*2.6f)*.55f + expf(-an*9)*.5f; col = mix(col, sunc, gl*(e>-.05f?1:.3f));
		if (e > .02f) { // cirrus
			float s = fbm(az*5.0929f*1.0f, el*22+fbm(az*2.5464f,el*6,16,3)*5, 32, 5); col = mix(col, lit, ss(.55f,.9f,s)*.3f*ss(.12f,.4f,e)*ss(1,.7f,e));
		}
		if (fete && e > .35f) { unsigned h = hs(x/2+9000,y/2); if (h%900 == 0) col = mix(col, v(1,.95,.9), ss(.35f,.8f,e)*.8f*rnd(x/2,y/2+5)); }
		if (an < .032f) col = mix(col, v(1,1,.94f), ss(.032f,.027f,an));
		float n1 = fbm(az*20.3718f, el*20, 128, 4)-.5f, n2 = fbm(az*20.3718f+0, el*20+90, 128, 4)-.5f;
		for (int i = 0; i < NC; i++) {
			Cloud *k = &C[i]; float du = remainderf(az-k->az, 6.2831853f)*cosf(k->el), dv = el-k->el;
			if (fabsf(du) > k->w*1.4f || dv < -k->w*.3f || dv > k->w*1.0f) continue;
			float px = du + n1*k->w*.10f, py = dv + n2*k->w*.10f; float best = -9, nx = 0, ny = 0, nz = 0, edge = 0;
			for (int j = 0; j < k->n; j++) {
				float dx = px-k->x[j], dy = py-k->y[j], r = k->r[j], q = r*r-dx*dx-dy*dy; if (q <= 0) continue;
				float z = sqrtf(q); float ed = 1-sqrtf(dx*dx+dy*dy)/r; if (ed > edge) edge = ed;
				if (z+k->z[j] > best) { best = z+k->z[j]; nx = dx/r; ny = dy/r; nz = z/r; }
			}
			if (best < -8) continue;
			float base = ss(-.05f*k->w, .03f*k->w, py + n1*k->w*.12f); // base plate et floue
			float al = ss(0,.12f,edge)*base; if (al <= 0) continue;
			float sx = sinf(remainderf(saz-k->az,6.2831853f)), sz = -cosf(remainderf(saz-k->az,6.2831853f)); // soleil derrière le nuage : sz<0
			float l = nx*sx*.75f + ny*.75f + nz*sz*.35f + n2*.35f; float hgt = py/(k->w*.45f); l += (hgt-.45f)*.35f;
			V cc = mix(shd, mdl, ss(-.25f,.05f,l)); cc = mix(cc, lit, ss(.12f,.42f,l));
			float near = 1-ss(0,.9f,fabsf(remainderf(saz-k->az,6.2831853f))); cc = mix(cc, sunc, near*(1-ss(0,.35f,edge))*.75f); // liseré à contre-jour
			cc = mix(cc, col, .42f*(1-ss(.03f,.32f,k->el))); // perspective aérienne
			col = mix(col, cc, al);
		}
		unsigned char *p = &o[(y*W+x)*3]; float dth = (rnd(x,y)-.5f);
		p[0] = fminf(fmaxf(col.x*255+dth,0),255); p[1] = fminf(fmaxf(col.y*255+dth,0),255); p[2] = fminf(fmaxf(col.z*255+dth,0),255);
	}
	FILE *f = fopen(a[2],"wb"); fprintf(f,"P6\n%d %d\n255\n",W,H); fwrite(o,1,W*H*3,f); fclose(f); return 0;
}
