// Précalcul de la lumière des cartes de X Damage (voir tools/bake/README.md).
// Entrée : triangles exportés par tools/bake/export_map.gd. Sorties brutes, assemblées par import_bake.gd :
//   sun.f32    profondeur vue du soleil (ombres), gi_a/gi_b.u8 volume de lumière indirecte, ao.u8 contact au sol
// gcc -O3 -march=native -ffast-math -fopenmp lightbake.c -lm -o lightbake
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <float.h>
typedef struct { float x, y, z; } V;
static inline V v(float x, float y, float z) { V r = {x, y, z}; return r; }
static inline V add(V a, V b) { return v(a.x+b.x, a.y+b.y, a.z+b.z); }
static inline V sub(V a, V b) { return v(a.x-b.x, a.y-b.y, a.z-b.z); }
static inline V mul(V a, float s) { return v(a.x*s, a.y*s, a.z*s); }
static inline V had(V a, V b) { return v(a.x*b.x, a.y*b.y, a.z*b.z); }
static inline float dot(V a, V b) { return a.x*b.x + a.y*b.y + a.z*b.z; }
static inline V cross(V a, V b) { return v(a.y*b.z-a.z*b.y, a.z*b.x-a.x*b.z, a.x*b.y-a.y*b.x); }
static inline V norm(V a) { return mul(a, 1.0f / sqrtf(dot(a, a) + 1e-20f)); }
static inline V mix(V a, V b, float t) { return add(mul(a, 1-t), mul(b, t)); }

typedef struct { V a, e1, e2, n, col; float emit; } Tri;
typedef struct { V lo, hi; int left, count; } Node; // count>0 : feuille (left = premier triangle)
static Tri *T; static int NT; static Node *N; static int NN; static V *C;

static void build(int ni, int s, int n) {
	V lo = v(1e9,1e9,1e9), hi = v(-1e9,-1e9,-1e9), cl = lo, ch = hi;
	for (int i = s; i < s+n; i++) {
		V p[3] = {T[i].a, add(T[i].a, T[i].e1), add(T[i].a, T[i].e2)};
		for (int k = 0; k < 3; k++) {
			lo = v(fminf(lo.x,p[k].x), fminf(lo.y,p[k].y), fminf(lo.z,p[k].z));
			hi = v(fmaxf(hi.x,p[k].x), fmaxf(hi.y,p[k].y), fmaxf(hi.z,p[k].z));
		}
		cl = v(fminf(cl.x,C[i].x), fminf(cl.y,C[i].y), fminf(cl.z,C[i].z));
		ch = v(fmaxf(ch.x,C[i].x), fmaxf(ch.y,C[i].y), fmaxf(ch.z,C[i].z));
	}
	N[ni].lo = lo; N[ni].hi = hi; N[ni].left = s; N[ni].count = n;
	if (n <= 4) return;
	V e = sub(ch, cl); int ax = e.x > e.y ? (e.x > e.z ? 0 : 2) : (e.y > e.z ? 1 : 2);
	float l = ((float*)&cl)[ax], w = ((float*)&e)[ax];
	if (w < 1e-6f) return;
	// SAH sur 16 tranches
	enum { B = 16 }; int cnt[B] = {0}; V bl[B], bh[B];
	for (int b = 0; b < B; b++) { bl[b] = v(1e9,1e9,1e9); bh[b] = v(-1e9,-1e9,-1e9); }
	for (int i = s; i < s+n; i++) {
		int b = (int)((((float*)&C[i])[ax] - l) / w * B); if (b >= B) b = B-1;
		cnt[b]++;
		V p[3] = {T[i].a, add(T[i].a, T[i].e1), add(T[i].a, T[i].e2)};
		for (int k = 0; k < 3; k++) {
			bl[b] = v(fminf(bl[b].x,p[k].x), fminf(bl[b].y,p[k].y), fminf(bl[b].z,p[k].z));
			bh[b] = v(fmaxf(bh[b].x,p[k].x), fmaxf(bh[b].y,p[k].y), fmaxf(bh[b].z,p[k].z));
		}
	}
	float best = 1e30f; int bi = -1;
	for (int c = 1; c < B; c++) {
		float cost = 0;
		for (int side = 0; side < 2; side++) {
			V a = v(1e9,1e9,1e9), z = v(-1e9,-1e9,-1e9); int m = 0;
			for (int b = side ? c : 0; b < (side ? B : c); b++) if (cnt[b]) {
				m += cnt[b];
				a = v(fminf(a.x,bl[b].x), fminf(a.y,bl[b].y), fminf(a.z,bl[b].z));
				z = v(fmaxf(z.x,bh[b].x), fmaxf(z.y,bh[b].y), fmaxf(z.z,bh[b].z));
			}
			if (m) { V d = sub(z, a); cost += m * (d.x*d.y + d.y*d.z + d.z*d.x); }
		}
		if (cost < best) { best = cost; bi = c; }
	}
	int i = s, j = s+n-1;
	while (i <= j) {
		int b = (int)((((float*)&C[i])[ax] - l) / w * B); if (b >= B) b = B-1;
		if (b < bi) i++;
		else { Tri t = T[i]; T[i] = T[j]; T[j] = t; V c = C[i]; C[i] = C[j]; C[j] = c; j--; }
	}
	int m = i - s; if (m == 0 || m == n) return;
	int L = NN; NN += 2; N[ni].left = L; N[ni].count = 0;
	build(L, s, m); build(L+1, s+m, n-m);
}

static int trace(V o, V d, float tmax, float *th) {
	V inv = v(1/(fabsf(d.x)<1e-9f?1e-9f:d.x), 1/(fabsf(d.y)<1e-9f?1e-9f:d.y), 1/(fabsf(d.z)<1e-9f?1e-9f:d.z));
	int st[64], sp = 0, hit = -1; st[sp++] = 0; float t = tmax;
	while (sp) {
		Node *n = &N[st[--sp]];
		float x1 = (n->lo.x-o.x)*inv.x, x2 = (n->hi.x-o.x)*inv.x, y1 = (n->lo.y-o.y)*inv.y, y2 = (n->hi.y-o.y)*inv.y,
			z1 = (n->lo.z-o.z)*inv.z, z2 = (n->hi.z-o.z)*inv.z;
		float a = fmaxf(fmaxf(fminf(x1,x2), fminf(y1,y2)), fmaxf(fminf(z1,z2), 0.0f));
		float b = fminf(fminf(fmaxf(x1,x2), fmaxf(y1,y2)), fminf(fmaxf(z1,z2), t));
		if (a > b) continue;
		if (n->count) {
			for (int i = n->left; i < n->left + n->count; i++) {
				Tri *q = &T[i]; V p = cross(d, q->e2); float det = dot(q->e1, p);
				if (fabsf(det) < 1e-12f) continue;
				float id = 1/det; V s = sub(o, q->a); float u = dot(s, p)*id; if (u < 0 || u > 1) continue;
				V r = cross(s, q->e1); float w = dot(d, r)*id; if (w < 0 || u+w > 1) continue;
				float h = dot(q->e2, r)*id; if (h > 1e-4f && h < t) { t = h; hit = i; }
			}
		} else {
			V dd = sub(N[n->left].lo, N[n->left+1].lo); // ordre approximatif
			int far = dot(dd, d) > 0 ? 0 : 1;
			st[sp++] = n->left + far; st[sp++] = n->left + (1-far);
		}
	}
	*th = t; return hit;
}

// --- paramètres -------------------------------------------------------------
static V SUN, SUNC, ZEN, HOR, GRD, GO; static int GX, GY, GZ; static float GS = 0.5f, EMIT = 3.0f;
static int SM = 2048; static float SR; static V SX, SY, SO; static float *SD;
static V *L0, *L1; static unsigned char *BAD;
#define GIMAX 2.0f

static V sky(V d) { return d.y > 0 ? mix(HOR, ZEN, sqrtf(fminf(d.y*1.5f, 1))) : mix(HOR, GRD, fminf(-d.y*4, 1)); }
static float sunvis(V p) {
	V q = sub(p, SO); float u = (dot(q,SX)/SR*0.5f+0.5f)*SM, w = (dot(q,SY)/SR*0.5f+0.5f)*SM;
	int x = (int)u, y = (int)w; if (x < 0 || y < 0 || x >= SM || y >= SM) return 1;
	return dot(q, SUN) >= SD[y*SM+x] - 0.12f; // profondeur = hauteur le long du soleil
}
static void lookup(V p, V *a, V *b) {
	float fx = (p.x-GO.x)/GS-0.5f, fy = (p.y-GO.y)/GS-0.5f, fz = (p.z-GO.z)/GS-0.5f;
	fx = fminf(fmaxf(fx,0),GX-1.001f); fy = fminf(fmaxf(fy,0),GY-1.001f); fz = fminf(fmaxf(fz,0),GZ-1.001f);
	int x = fx, y = fy, z = fz; fx -= x; fy -= y; fz -= z; *a = v(0,0,0); *b = v(0,0,0);
	for (int k = 0; k < 8; k++) {
		int i = k&1, j = k>>1&1, l = k>>2; float w = (i?fx:1-fx)*(j?fy:1-fy)*(l?fz:1-fz);
		int id = (z+l)*GX*GY + (y+j)*GX + x+i; *a = add(*a, mul(L0[id], w)); *b = add(*b, mul(L1[id], w));
	}
}
static V shade(V p, V d, float far, int pass, int *back) {
	float t; int h = trace(p, d, far, &t); if (h < 0) return sky(d);
	Tri *q = &T[h]; V n = q->n; if (dot(n, d) > 0) { *back += 1; return v(0,0,0); }
	if (q->emit > 0) return mul(q->col, EMIT * q->emit);
	V at = add(p, mul(d, t)); V l = v(0,0,0);
	float nd = dot(n, SUN); if (nd > 0) l = mul(SUNC, nd * sunvis(add(at, mul(n, 0.08f))));
	if (pass) { V a, b; lookup(add(at, mul(n, 0.35f)), &a, &b); l = add(l, mul(a, fmaxf(0.2f, 1 + 1.5f*dot(n, b)))); }
	else l = add(l, mul(HOR, 0.25f));
	return had(q->col, l);
}

static float arg(int c, char **a, const char *k, int i, float d) {
	for (int j = 1; j < c; j++) if (!strcmp(a[j], k) && j+1+i < c) return atof(a[j+1+i]); return d;
}
static V argv3(int c, char **a, const char *k, V d) { return v(arg(c,a,k,0,d.x), arg(c,a,k,1,d.y), arg(c,a,k,2,d.z)); }
static void dump(const char *dir, const char *n, void *p, size_t s) {
	char b[512]; snprintf(b, 512, "%s/%s", dir, n); FILE *f = fopen(b, "wb"); fwrite(p, 1, s, f); fclose(f);
}

int main(int c, char **a) {
	FILE *f = fopen(a[1], "rb"); const char *dir = a[2]; if (!f) return 1;
	if (fread(&NT, 4, 1, f) != 1) return 1;
	T = malloc(sizeof(Tri)*NT); C = malloc(sizeof(V)*NT); N = malloc(sizeof(Node)*2*NT);
	for (int i = 0; i < NT; i++) {
		float r[13]; if (fread(r, 4, 13, f) != 13) return 1;
		V p = v(r[0],r[1],r[2]), q = v(r[3],r[4],r[5]), s = v(r[6],r[7],r[8]);
		T[i].a = p; T[i].e1 = sub(q,p); T[i].e2 = sub(s,p); T[i].n = norm(cross(T[i].e1, T[i].e2));
		T[i].col = v(r[9],r[10],r[11]); T[i].emit = r[12]; C[i] = mul(add(add(p,q),s), 1/3.f);
	}
	fclose(f); NN = 1; build(0, 0, NT); printf("%d triangles, %d noeuds\n", NT, NN);
	SUN = norm(argv3(c,a,"-sun",v(0.5,0.6,0.5))); SUNC = argv3(c,a,"-sunc",v(2,1.8,1.5));
	ZEN = argv3(c,a,"-zen",v(.3,.4,.8)); HOR = argv3(c,a,"-hor",v(.9,.7,.6)); GRD = argv3(c,a,"-grd",v(.3,.3,.3));
	EMIT = arg(c,a,"-emit",0,3); SR = arg(c,a,"-sr",0,64);
	GO = argv3(c,a,"-org",v(-36,-0.5,-52)); GX = arg(c,a,"-dim",0,144); GY = arg(c,a,"-dim",1,24); GZ = arg(c,a,"-dim",2,208);
	int RAYS = arg(c,a,"-rays",0,96);
	SX = norm(cross(v(0,1,0), SUN)); SY = cross(SUN, SX); SO = v(0,0,0);
	SD = malloc(4L*SM*SM);
	#pragma omp parallel for schedule(dynamic,16)
	for (int y = 0; y < SM; y++) for (int x = 0; x < SM; x++) {
		V o = add(add(mul(SX, ((x+.5f)/SM*2-1)*SR), mul(SY, ((y+.5f)/SM*2-1)*SR)), mul(SUN, 150));
		float t; int h = trace(o, mul(SUN,-1), 400, &t); SD[y*SM+x] = h < 0 ? -200 : 150 - t;
	}
	dump(dir, "sun.f32", SD, 4L*SM*SM); printf("ombres ok\n");
	long NV = (long)GX*GY*GZ; L0 = calloc(NV,sizeof(V)); L1 = calloc(NV,sizeof(V)); BAD = calloc(NV,1);
	V *A = calloc(NV,sizeof(V)), *Bb = calloc(NV,sizeof(V));
	V *D = malloc(sizeof(V)*RAYS);
	for (int i = 0; i < RAYS; i++) { float z = 1-(2*i+1.f)/RAYS, r = sqrtf(1-z*z), p = i*2.399963f; D[i] = v(r*cosf(p), z, r*sinf(p)); }
	for (int pass = 0; pass < 3; pass++) {
		#pragma omp parallel for schedule(dynamic,1)
		for (int z = 0; z < GZ; z++) for (int y = 0; y < GY; y++) for (int x = 0; x < GX; x++) {
			long id = (long)z*GX*GY + y*GX + x; V p = v(GO.x+(x+.5f)*GS, GO.y+(y+.5f)*GS, GO.z+(z+.5f)*GS);
			if (p.y < 0.05f) p.y = 0.05f;
			unsigned h = x*73856093u ^ y*19349663u ^ z*83492791u; float an = (h % 1024) / 1024.f * 6.2831853f, ca = cosf(an), sa = sinf(an);
			V s = v(0,0,0), g = v(0,0,0); int back = 0, step = pass < 2 ? 2 : 1, m = 0;
			for (int i = (h>>10)%step; i < RAYS; i += step, m++) {
				V d = v(D[i].x*ca-D[i].z*sa, D[i].y, D[i].x*sa+D[i].z*ca); V l = shade(p, d, 120, pass, &back);
				float mx = fmaxf(l.x, fmaxf(l.y, l.z)); if (mx > 6) l = mul(l, 6/mx);
				s = add(s, l); g = add(g, mul(d, (l.x+l.y+l.z)/3));
			}
			BAD[id] = back > m/5;
			float w = 1.f/fmaxf(m-back,1); A[id] = mul(s, w); float lum = (A[id].x+A[id].y+A[id].z)/3 + 1e-4f;
			Bb[id] = mul(g, w/lum);
		}
		// Voxels dans la matière : remplis par leurs voisins (évite les fuites sombres)
		for (int it = 0; it < 4; it++) {
			unsigned char *nb = malloc(NV); memcpy(nb, BAD, NV);
			#pragma omp parallel for
			for (int z = 0; z < GZ; z++) for (int y = 0; y < GY; y++) for (int x = 0; x < GX; x++) {
				long id = (long)z*GX*GY + y*GX + x; if (!BAD[id]) continue; V s = v(0,0,0), g = s; int m = 0;
				for (int k = -1; k < 2; k++) for (int j = -1; j < 2; j++) for (int i = -1; i < 2; i++) {
					int X = x+i, Y = y+j, Z = z+k; if (X<0||Y<0||Z<0||X>=GX||Y>=GY||Z>=GZ) continue;
					long q = (long)Z*GX*GY + Y*GX + X; if (BAD[q]) continue; s = add(s, A[q]); g = add(g, Bb[q]); m++;
				}
				if (m) { A[id] = mul(s, 1.f/m); Bb[id] = mul(g, 1.f/m); nb[id] = 0; }
			}
			memcpy(BAD, nb, NV); free(nb);
		}
		memcpy(L0, A, NV*sizeof(V)); memcpy(L1, Bb, NV*sizeof(V)); printf("passe %d ok\n", pass);
	}
	unsigned char *o1 = malloc(NV*4), *o2 = malloc(NV*4);
	for (long i = 0; i < NV; i++) {
		float *p = (float*)&L0[i], *q = (float*)&L1[i];
		for (int k = 0; k < 3; k++) {
			o1[i*4+k] = (unsigned char)(255*sqrtf(fminf(p[k]/GIMAX, 1))+.5f);
			o2[i*4+k] = (unsigned char)(255*fminf(fmaxf(q[k]*.5f+.5f,0),1)+.5f);
		}
		o1[i*4+3] = o2[i*4+3] = 255;
	}
	dump(dir, "gi_a.u8", o1, NV*4); dump(dir, "gi_b.u8", o2, NV*4);
	// Occlusion de contact au sol (12 points par mètre)
	int AX = GX*GS*12, AZ = GZ*GS*12; unsigned char *ao = malloc((long)AX*AZ);
	#pragma omp parallel for schedule(dynamic,4)
	for (int z = 0; z < AZ; z++) for (int x = 0; x < AX; x++) {
		V p = v(GO.x+(x+.5f)/12, 0.02f, GO.z+(z+.5f)/12); float s = 0; int M = 40;
		float r0 = ((x*7+z*13)%31)/31.f*6.2831853f;
		for (int i = 0; i < M; i++) {
			float u = (i+.5f)/M, r = sqrtf(u), ph = i*2.399963f + r0; float t;
			if (trace(p, v(r*cosf(ph), sqrtf(1-u), r*sinf(ph)), 2.5f, &t) < 0) s += 1; else s += t/2.5f*0.8f;
		}
		ao[z*AX+x] = (unsigned char)(255*s/M);
	}
	dump(dir, "ao.u8", ao, (long)AX*AZ); printf("ao %d x %d\n", AX, AZ);
	return 0;
}
