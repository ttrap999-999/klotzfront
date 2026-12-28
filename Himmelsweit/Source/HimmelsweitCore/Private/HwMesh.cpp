#include "HwMesh.h"
#include <algorithm>
#include <cmath>

namespace hw
{
namespace
{
Vec3 operator+(Vec3 a, Vec3 b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
Vec3 operator-(Vec3 a, Vec3 b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
Vec3 operator*(Vec3 a, double s) { return {a.x * s, a.y * s, a.z * s}; }
double Dot(Vec3 a, Vec3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
Vec3 Cross(Vec3 a, Vec3 b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
Vec3 Norm(Vec3 a)
{
	const double l = std::sqrt(Dot(a, a));
	return l > 1e-9 ? a * (1 / l) : Vec3{0, 0, 1};
}
Vec3 Mix(Vec3 a, Vec3 b, double t) { return a + (b - a) * t; }

struct Builder
{
	std::vector<MeshPart> parts;
	MeshPart& New(const char* n, MeshMaterial m, MeshAnim an = MeshAnim::None, Vec3 pivot = {}, Vec3 axis = {0, 1, 0})
	{
		MeshPart p;
		p.name = n; p.material = m; p.anim = an; p.pivot = pivot; p.axis = Norm(axis);
		parts.push_back(p);
		return parts.back();
	}
};

/** Dreieck mit gewuenschter Aussenrichtung; ordnet den Drehsinn selbst. */
void Tri(MeshPart& m, int a, int b, int c)
{
	const auto& v = m.vertices;
	const size_t A = static_cast<size_t>(a), B = static_cast<size_t>(b), C = static_cast<size_t>(c);
	const Vec3 g = Cross(v[B] - v[A], v[C] - v[A]);
	if (Dot(g, g) < 1e-16) return;
	const Vec3 n = m.normals[A] + m.normals[B] + m.normals[C];
	if (Dot(g, n) > 0) std::swap(b, c);
	m.indices.insert(m.indices.end(), {a, b, c});
}
int Add(MeshPart& m, Vec3 p, Vec3 n)
{
	m.vertices.push_back(p - m.pivot);
	m.normals.push_back(Norm(n));
	return static_cast<int>(m.vertices.size()) - 1;
}
void Quad(MeshPart& m, Vec3 a, Vec3 b, Vec3 c, Vec3 d, Vec3 outward)
{
	Vec3 n = Norm(Cross(c - a, d - b));
	if (Dot(n, outward) < 0) n = n * -1;
	const int i = Add(m, a, n);
	Add(m, b, n); Add(m, c, n); Add(m, d, n);
	Tri(m, i, i + 1, i + 2);
	Tri(m, i, i + 2, i + 3);
}
void Box(MeshPart& m, Vec3 c, Vec3 h)
{
	const auto P = [&](int x, int y, int z) { return Vec3{c.x + x * h.x, c.y + y * h.y, c.z + z * h.z}; };
	Quad(m, P(1, -1, -1), P(1, 1, -1), P(1, 1, 1), P(1, -1, 1), {1, 0, 0});
	Quad(m, P(-1, -1, -1), P(-1, 1, -1), P(-1, 1, 1), P(-1, -1, 1), {-1, 0, 0});
	Quad(m, P(-1, 1, -1), P(1, 1, -1), P(1, 1, 1), P(-1, 1, 1), {0, 1, 0});
	Quad(m, P(-1, -1, -1), P(1, -1, -1), P(1, -1, 1), P(-1, -1, 1), {0, -1, 0});
	Quad(m, P(-1, -1, 1), P(1, -1, 1), P(1, 1, 1), P(-1, 1, 1), {0, 0, 1});
	Quad(m, P(-1, -1, -1), P(1, -1, -1), P(1, 1, -1), P(-1, 1, -1), {0, 0, -1});
}

/** Rumpfquerschnitt: Superellipse. */
struct Section { double x, z, halfW, halfH, power; };
Section Interp(const std::vector<Section>& s, double x)
{
	if (x >= s.front().x) return s.front();
	for (size_t i = 0; i + 1 < s.size(); ++i)
		if (x <= s[i].x && x >= s[i + 1].x)
		{
			const double t = (s[i].x - x) / (s[i].x - s[i + 1].x), u = t * t * (3 - 2 * t) * 0.5 + t * 0.5;
			return {x, Lerp(s[i].z, s[i + 1].z, u), Lerp(s[i].halfW, s[i + 1].halfW, u), Lerp(s[i].halfH, s[i + 1].halfH, u), Lerp(s[i].power, s[i + 1].power, u)};
		}
	return s.back();
}
/** Rumpf aus Querschnitten; a0..a1 in Grad (0 = rechts, 90 = oben) erlaubt Teilschalen (Kabinenhaube). */
void Loft(MeshPart& m, const std::vector<Section>& keys, double x0, double x1, int rings, int seg, double a0 = 0, double a1 = 360, double grow = 0)
{
	const bool closed = a1 - a0 >= 359.9;
	const auto point = [&](double x, double deg) {
		const Section s = Interp(keys, x);
		const double c = std::cos(deg * kDegToRad), sn = std::sin(deg * kDegToRad), e = 2 / s.power;
		return Vec3{x, (s.halfW + grow) * (c < 0 ? -1 : 1) * std::pow(std::fabs(c), e), s.z + (s.halfH + grow) * (sn < 0 ? -1 : 1) * std::pow(std::fabs(sn), e)};
	};
	const int base = static_cast<int>(m.vertices.size());
	const double dx = (x1 - x0) / rings;
	for (int r = 0; r <= rings; ++r)
		for (int k = 0; k <= seg; ++k)
		{
			const double x = x0 + dx * r, a = a0 + (a1 - a0) * k / seg;
			const Vec3 p = point(x, a);
			const Vec3 tu = point(x + dx * 0.05, a) - point(x - dx * 0.05, a), tv = point(x, a + 1) - point(x, a - 1);
			Vec3 n = Cross(tu, tv);
			const Section s = Interp(keys, x);
			const Vec3 out{0, p.y, p.z - s.z};
			if (Dot(n, out) < 0) n = n * -1;
			if (Dot(n, n) < 1e-14) n = {x > (x0 + x1) / 2 ? 1.0 : -1.0, 0, 0};
			Add(m, p, n);
		}
	for (int r = 0; r < rings; ++r)
		for (int k = 0; k < seg; ++k)
		{
			const int i = base + r * (seg + 1) + k, j = i + seg + 1;
			Tri(m, i, i + 1, j + 1);
			Tri(m, i, j + 1, j);
		}
	if (!closed) return;
	for (int end = 0; end < 2; ++end)
	{
		const double x = end ? x1 : x0;
		const Vec3 n{(end ? x1 - x0 : x0 - x1) > 0 ? 1.0 : -1.0, 0, 0};
		const int c = Add(m, {x, 0, Interp(keys, x).z}, n);
		for (int k = 0; k <= seg; ++k) Add(m, point(x, a0 + (a1 - a0) * k / seg), n);
		for (int k = 0; k < seg; ++k) Tri(m, c, c + 1 + k, c + 2 + k);
	}
}

/** Symmetrisches Profil: halbe Dicke an Stelle t (0 = Nase, 1 = Hinterkante). */
double Thick(double t) { return 5 * (0.2969 * std::sqrt(t) - 0.1260 * t - 0.3516 * t * t + 0.2843 * t * t * t - 0.1036 * t * t * t * t); }

struct Rib { Vec3 le; double chord; };
/** Fluegelstueck zwischen zwei Rippen, Profilbereich t0..t1. up = Dickenrichtung. */
void Panel(MeshPart& m, Rib a, Rib b, double t0, double t1, double thick, double camber, Vec3 up, int n = 10)
{
	const auto pt = [&](const Rib& r, double t, int side) {
		const double c = camber * 4 * t * (1 - t);
		return r.le + Vec3{-t * r.chord, 0, 0} + up * ((c + side * Thick(t) * thick) * r.chord);
	};
	const Vec3 span = b.le - a.le;
	for (int side : {1, -1})
	{
		const int base = static_cast<int>(m.vertices.size());
		for (int i = 0; i <= n; ++i)
		{
			const double u = static_cast<double>(i) / n, t = t0 < 0.01 ? t0 + (t1 - t0) * u * u : Lerp(t0, t1, u);
			const double d = 0.004;
			const Vec3 tan = pt(a, std::fmin(t + d, 1), side) - pt(a, std::fmax(t - d, 0), side);
			Vec3 nn = Cross(tan, span);
			if (Dot(nn, up * side) < 0) nn = nn * -1;
			if (t < 0.002) nn = {1, 0, 0};
			Add(m, pt(a, t, side), nn);
			Add(m, pt(b, t, side), nn);
		}
		for (int i = 0; i < n; ++i)
		{
			const int k = base + i * 2;
			Tri(m, k, k + 1, k + 3);
			Tri(m, k, k + 3, k + 2);
		}
	}
	// Abschluss: Stirnseiten und offene Vorder-/Hinterkante
	for (int e = 0; e < 2; ++e)
	{
		const Rib& r = e ? b : a;
		const Vec3 nrm = Norm(span) * (e ? 1.0 : -1.0);
		for (int i = 0; i < n; ++i)
		{
			const double u0 = Lerp(t0, t1, static_cast<double>(i) / n), u1 = Lerp(t0, t1, static_cast<double>(i + 1) / n);
			Quad(m, pt(r, u0, 1), pt(r, u1, 1), pt(r, u1, -1), pt(r, u0, -1), nrm);
		}
	}
	if (t0 > 0.01) Quad(m, pt(a, t0, 1), pt(b, t0, 1), pt(b, t0, -1), pt(a, t0, -1), {1, 0, 0});
	if (t1 < 0.99) Quad(m, pt(a, t1, 1), pt(b, t1, 1), pt(b, t1, -1), pt(a, t1, -1), {-1, 0, 0});
}
Rib MixRib(Rib a, Rib b, double t) { return {Mix(a.le, b.le, t), Lerp(a.chord, b.chord, t)}; }

/** Stab zwischen zwei Punkten mit elliptischem Querschnitt. */
void Rod(MeshPart& m, Vec3 a, Vec3 b, double r0, double r1, int seg = 12)
{
	const Vec3 d = Norm(b - a), u = Norm(Cross(d, std::fabs(d.z) < 0.9 ? Vec3{0, 0, 1} : Vec3{1, 0, 0})), v = Cross(d, u);
	const int base = static_cast<int>(m.vertices.size());
	for (int k = 0; k <= seg; ++k)
	{
		const double t = 2 * kPi * k / seg;
		const Vec3 n = u * std::cos(t) + v * std::sin(t);
		Add(m, a + n * r0, n);
		Add(m, b + n * r1, n);
	}
	for (int k = 0; k < seg; ++k)
	{
		const int i = base + 2 * k;
		Tri(m, i, i + 1, i + 3);
		Tri(m, i, i + 3, i + 2);
	}
	for (int e = 0; e < 2; ++e)
	{
		const Vec3 n = e ? d : d * -1, c = e ? b : a;
		const int ci = Add(m, c, n);
		for (int k = 0; k <= seg; ++k)
		{
			const double t = 2 * kPi * k / seg;
			Add(m, c + (u * std::cos(t) + v * std::sin(t)) * (e ? r1 : r0), n);
		}
		for (int k = 0; k < seg; ++k) Tri(m, ci, ci + 1 + k, ci + 2 + k);
	}
}
void Wheel(Builder& b, const char* name, Vec3 c, double r, double w, MeshAnim an, Vec3 pivot)
{
	auto& t = b.New(name, MeshMaterial::Tire, an, pivot);
	Rod(t, c - Vec3{0, w / 2, 0}, c + Vec3{0, w / 2, 0}, r, r, 24);
	auto& h = b.New((std::string(name) + "Felge").c_str(), MeshMaterial::Metal, an, pivot);
	Rod(h, c - Vec3{0, w / 2 + 0.008, 0}, c + Vec3{0, w / 2 + 0.008, 0}, r * 0.55, r * 0.55, 20);
}

struct WingPlan { Vec3 root; double rootChord, tipChord, halfSpan, sweep, dihedral, thick, camber; double flapEnd; bool flaps, spoiler; };
void Wings(Builder& b, const WingPlan& w)
{
	for (int side : {-1, 1})
	{
		const bool L = side < 0;
		const Rib r{w.root + Vec3{0, side * w.root.y - w.root.y, 0}, w.rootChord};
		const Rib t{{w.root.x - w.sweep, side * w.halfSpan, w.root.z + w.dihedral}, w.tipChord};
		const double sp[] = {0, 0.06, w.flapEnd, 0.95, 1};
		auto& fix = b.New(L ? "FluegelL" : "FluegelR", MeshMaterial::Paint);
		Panel(fix, r, t, 0, 0.74, w.thick, w.camber, {0, 0, 1}, 14);
		Panel(fix, MixRib(r, t, sp[0]), MixRib(r, t, sp[1]), 0.74, 1, w.thick, w.camber, {0, 0, 1}, 4);
		Panel(fix, MixRib(r, t, sp[3]), MixRib(r, t, sp[4]), 0.74, 1, w.thick, w.camber, {0, 0, 1}, 4);
		auto& tip = b.New(L ? "RandbogenL" : "RandbogenR", MeshMaterial::Accent);
		Rib o = t;
		o.le = o.le + Vec3{-t.chord * 0.25, side * t.chord * 0.18, t.chord * 0.05};
		o.chord = t.chord * 0.6;
		Panel(tip, t, o, 0, 1, w.thick, w.camber, {0, 0, 1}, 10);
		const auto hinge = [&](double s) { const Rib q = MixRib(r, t, s); return q.le + Vec3{-0.75 * q.chord, 0, w.camber * 0.75 * q.chord}; };
		const auto surf = [&](const char* n, MeshAnim an, double s0, double s1, MeshMaterial mat) {
			auto& p = b.New(n, mat, an, hinge(s0), (hinge(s1) - hinge(s0)) * side);
			Panel(p, MixRib(r, t, s0 + 0.003), MixRib(r, t, s1 - 0.003), 0.75, 1, w.thick, w.camber, {0, 0, 1}, 5);
		};
		surf(L ? "KlappeL" : "KlappeR", w.flaps ? (L ? MeshAnim::FlapL : MeshAnim::FlapR) : MeshAnim::None, sp[1], sp[2], MeshMaterial::Paint);
		surf(L ? "QuerruderL" : "QuerruderR", L ? MeshAnim::AileronL : MeshAnim::AileronR, sp[2], sp[3], MeshMaterial::Accent);
		if (w.spoiler)
		{
			const Rib a = MixRib(r, t, 0.28), c = MixRib(r, t, 0.42);
			const auto top = [&](const Rib& q, double x) { return q.le + Vec3{-x * q.chord, 0, (w.camber * 4 * x * (1 - x) + Thick(x) * w.thick + 0.004) * q.chord}; };
			auto& p = b.New(L ? "BremsklappeL" : "BremsklappeR", MeshMaterial::Accent, L ? MeshAnim::SpoilerL : MeshAnim::SpoilerR, top(a, 0.5), (top(c, 0.5) - top(a, 0.5)) * side);
			const Vec3 up{0, 0, 0.008};
			Quad(p, top(a, 0.5) + up, top(c, 0.5) + up, top(c, 0.6) + up, top(a, 0.6) + up, {0, 0, 1});
			Quad(p, top(a, 0.5), top(c, 0.5), top(c, 0.6), top(a, 0.6), {0, 0, -1});
		}
	}
}
void Tail(Builder& b, Vec3 finRoot, double finRootC, double finTipC, double finH, double finSweep, Vec3 hRoot, double hRootC, double hTipC, double hSpan, double hSweep)
{
	const Rib fr{finRoot, finRootC}, ft{finRoot + Vec3{-finSweep, 0, finH}, finTipC};
	auto& f = b.New("Seitenflosse", MeshMaterial::Paint);
	Panel(f, fr, ft, 0, 0.62, 0.10, 0, {0, 1, 0});
	const auto fh = [&](const Rib& r) { return r.le + Vec3{-0.63 * r.chord, 0, 0}; };
	auto& rd = b.New("Seitenruder", MeshMaterial::Accent, MeshAnim::Rudder, fh(fr), fh(ft) - fh(fr));
	Panel(rd, MixRib(fr, ft, 0.02), MixRib(fr, ft, 0.98), 0.63, 1, 0.10, 0, {0, 1, 0}, 5);
	auto& e = b.New("Hoehenruder", MeshMaterial::Paint, MeshAnim::Elevator, {hRoot.x - 0.60 * hRootC, 0, hRoot.z}, {0, 1, 0});
	const size_t ei = b.parts.size() - 1;
	(void)e;
	auto& h = b.New("Hoehenflosse", MeshMaterial::Paint);
	for (int side : {-1, 1})
	{
		const Rib r{hRoot, hRootC}, t{hRoot + Vec3{-hSweep, side * hSpan, 0}, hTipC};
		Panel(h, r, t, 0, 0.59, 0.09, 0, {0, 0, 1});
		Panel(b.parts[ei], MixRib(r, t, 0.05), MixRib(r, t, 0.97), 0.60, 1, 0.09, 0, {0, 0, 1}, 5);
	}
}

std::vector<MeshPart> Prop(const AircraftSpec&)
{
	Builder b;
	const std::vector<Section> f = {{2.12, -0.02, 0.10, 0.10, 2}, {2.0, -0.02, 0.38, 0.30, 2.4}, {1.5, -0.04, 0.50, 0.42, 2.8}, {0.95, -0.02, 0.56, 0.50, 3.2},
		{0.35, 0.16, 0.58, 0.72, 3.4}, {-0.7, 0.18, 0.56, 0.72, 3.2}, {-1.6, 0.10, 0.44, 0.52, 2.8}, {-3.2, 0.08, 0.22, 0.27, 2.3}, {-5.0, 0.12, 0.05, 0.12, 2}};
	Loft(b.New("Rumpf", MeshMaterial::Paint), f, 2.12, -5.0, 60, 40);
	// Zierstreifen und Scheiben liegen knapp ueber der Rumpfhaut
	Loft(b.New("StreifenR", MeshMaterial::Accent), f, 1.9, -4.6, 44, 3, -14, 2, 0.006);
	Loft(b.New("StreifenL", MeshMaterial::Accent), f, 1.9, -4.6, 44, 3, 178, 194, 0.006);
	Loft(b.New("Frontscheibe", MeshMaterial::Glass), f, 0.92, 0.22, 10, 18, 32, 148, 0.008);
	Loft(b.New("FensterR", MeshMaterial::Glass), f, 0.16, -0.62, 8, 8, 14, 50, 0.008);
	Loft(b.New("FensterL", MeshMaterial::Glass), f, 0.16, -0.62, 8, 8, 130, 166, 0.008);
	Loft(b.New("HeckfensterR", MeshMaterial::Glass), f, -0.72, -1.35, 8, 8, 16, 48, 0.008);
	Loft(b.New("HeckfensterL", MeshMaterial::Glass), f, -0.72, -1.35, 8, 8, 132, 164, 0.008);
	Wings(b, {{0.55, 0, 0.90}, 1.62, 1.18, 5.4, 0.18, 0.16, 0.13, 0.022, 0.52, true, false});
	auto& s = b.New("Streben", MeshMaterial::Paint);
	for (int d : {-1, 1}) Rod(s, {0.1, d * 0.52, -0.42}, {0.0, d * 2.6, 0.92}, 0.035, 0.035);
	Tail(b, {-3.9, 0, 0.28}, 1.25, 0.65, 1.25, 0.75, {-4.05, 0, 0.18}, 0.95, 0.62, 1.7, 0.18);
	Rod(b.New("Spinner", MeshMaterial::Metal, MeshAnim::Propeller, {2.12, 0, 0}, {1, 0, 0}), {2.08, 0, 0}, {2.38, 0, 0}, 0.15, 0.03, 20);
	auto& p = b.New("Propeller", MeshMaterial::Dark, MeshAnim::Propeller, {2.16, 0, 0}, {1, 0, 0});
	for (int d : {-1, 1})
		for (int k = 0; k < 6; ++k)
		{
			const double r0 = 0.12 + k * 0.142, r1 = r0 + 0.142;
			const auto tw = [&](double r) { return std::atan2(0.42, 2.2 * r); };
			const auto w = [&](double r) { return 0.075 * (1 - 0.5 * std::pow(r / 0.97, 4)); };
			const auto P = [&](double r, int e, double off) { return Vec3{2.16 + e * w(r) * std::sin(tw(r)) + off, d * e * w(r) * std::cos(tw(r)), d * r}; };
			Quad(p, P(r0, -1, 0.012), P(r0, 1, 0.012), P(r1, 1, 0.006), P(r1, -1, 0.006), {1, 0, 0});
			Quad(p, P(r0, -1, -0.012), P(r0, 1, -0.012), P(r1, 1, -0.006), P(r1, -1, -0.006), {-1, 0, 0});
		}
	Rod(b.New("PropScheibe", MeshMaterial::PropDisc, MeshAnim::PropDisc, {2.16, 0, 0}, {1, 0, 0}), {2.155, 0, 0}, {2.165, 0, 0}, 0.97, 0.97, 40);
	const Vec3 np{1.35, 0, -0.4};
	Rod(b.New("BugfahrwerkBein", MeshMaterial::Metal, MeshAnim::GearSteer, np, {0, 0, 1}), {1.35, 0, -0.35}, {1.35, 0, -1.02}, 0.035, 0.03);
	Wheel(b, "Bugrad", {1.35, 0, -1.04}, 0.18, 0.13, MeshAnim::GearSteer, np);
	auto& g = b.New("Fahrwerksbeine", MeshMaterial::Paint);
	for (int d : {-1, 1})
	{
		Rod(g, {-0.28, d * 0.4, -0.45}, {-0.32, d * 1.2, -1.0}, 0.05, 0.032);
		Wheel(b, d < 0 ? "HauptradL" : "HauptradR", {-0.32, d * 1.25, -1.0}, 0.22, 0.15, MeshAnim::None, {});
	}
	return b.parts;
}

std::vector<MeshPart> Glider(const AircraftSpec&)
{
	Builder b;
	const std::vector<Section> f = {{2.15, -0.12, 0.02, 0.02, 2}, {1.9, -0.10, 0.17, 0.16, 2}, {1.3, -0.02, 0.29, 0.34, 2.1}, {0.6, 0.06, 0.32, 0.42, 2.1},
		{-0.2, 0.06, 0.29, 0.38, 2.1}, {-1.0, 0.06, 0.15, 0.19, 2}, {-2.2, 0.08, 0.09, 0.11, 2}, {-4.3, 0.12, 0.06, 0.09, 2}};
	Loft(b.New("Rumpf", MeshMaterial::Paint), f, 2.15, -4.3, 60, 36);
	Loft(b.New("Haube", MeshMaterial::Glass), f, 1.75, 0.05, 24, 20, 18, 162, 0.008);
	Wings(b, {{0.32, 0, 0.30}, 0.92, 0.38, 7.45, 0.22, 0.42, 0.13, 0.03, 0.58, false, true});
	Tail(b, {-3.45, 0, 0.18}, 0.95, 0.55, 1.15, 0.35, {-3.75, 0, 1.30}, 0.55, 0.34, 1.2, 0.08);
	Wheel(b, "Hauptrad", {0.25, 0, -0.52}, 0.2, 0.14, MeshAnim::None, {});
	Wheel(b, "Spornrad", {-3.9, 0, 0.0}, 0.1, 0.06, MeshAnim::None, {});
	return b.parts;
}

std::vector<MeshPart> Jet(const AircraftSpec&)
{
	Builder b;
	const std::vector<Section> f = {{5.0, -0.28, 0.02, 0.02, 2}, {4.4, -0.22, 0.22, 0.20, 2}, {3.3, -0.10, 0.42, 0.42, 2.2}, {2.2, 0.0, 0.52, 0.62, 2.3},
		{0.9, 0.04, 0.60, 0.70, 2.5}, {-0.8, 0.0, 0.64, 0.62, 2.6}, {-2.6, 0.0, 0.54, 0.52, 2.3}, {-4.4, 0.02, 0.34, 0.34, 2}};
	Loft(b.New("Rumpf", MeshMaterial::Paint), f, 5.0, -4.4, 70, 44);
	std::vector<Section> c = {{3.35, 0.30, 0.03, 0.02, 2}, {2.9, 0.36, 0.30, 0.28, 2.1}, {1.9, 0.48, 0.42, 0.52, 2.1}, {0.8, 0.50, 0.42, 0.52, 2.1}, {-0.6, 0.42, 0.30, 0.34, 2.1}, {-1.7, 0.40, 0.06, 0.10, 2}};
	Loft(b.New("Haube", MeshMaterial::Glass), c, 3.35, -0.2, 26, 22, 5, 175);
	Loft(b.New("Haubenruecken", MeshMaterial::Paint), c, -0.2, -1.7, 12, 22, 0, 180);
	Loft(b.New("StreifenR", MeshMaterial::Accent), f, 4.2, -4.2, 40, 3, -8, 6, 0.008);
	Loft(b.New("StreifenL", MeshMaterial::Accent), f, 4.2, -4.2, 40, 3, 174, 188, 0.008);
	for (int d : {-1, 1})
	{
		std::vector<Section> e = {{1.15, -0.02, 0.20, 0.30, 3}, {0.9, -0.02, 0.24, 0.34, 3}, {-1.0, 0, 0.22, 0.34, 2.6}, {-2.6, 0, 0.05, 0.12, 2}};
		MeshPart& in = b.New(d < 0 ? "EinlaufL" : "EinlaufR", MeshMaterial::Paint);
		Loft(in, e, 1.15, -2.6, 24, 24);
		for (auto& v : in.vertices) v.y += d * 0.66;
		MeshPart& hole = b.New(d < 0 ? "EinlaufTiefeL" : "EinlaufTiefeR", MeshMaterial::Dark);
		Box(hole, {1.15, d * 0.66, -0.02}, {0.006, 0.15, 0.24});
	}
	Rod(b.New("Duese", MeshMaterial::Metal), {-4.2, 0, 0.02}, {-4.75, 0, 0.02}, 0.33, 0.26, 28);
	Rod(b.New("DueseInnen", MeshMaterial::Dark), {-4.70, 0, 0.02}, {-4.76, 0, 0.02}, 0.21, 0.21, 24);
	Wings(b, {{0.95, 0, -0.30}, 2.45, 1.05, 4.75, 0.95, 0.30, 0.11, 0.012, 0.52, true, true});
	Tail(b, {-2.6, 0, 0.35}, 1.9, 0.8, 1.55, 1.25, {-3.3, 0, 0.20}, 1.25, 0.65, 1.95, 0.6);
	const Vec3 np{3.3, 0, -0.35};
	Rod(b.New("BugfahrwerkBein", MeshMaterial::Metal, MeshAnim::Gear, np), {3.3, 0, -0.35}, {3.3, 0, -1.15}, 0.05, 0.04);
	Wheel(b, "Bugrad", {3.3, 0, -1.18}, 0.22, 0.14, MeshAnim::Gear, np);
	for (int d : {-1, 1})
	{
		const Vec3 q{-0.55, d * 1.35, -0.3};
		Rod(b.New(d < 0 ? "HauptbeinL" : "HauptbeinR", MeshMaterial::Metal, MeshAnim::Gear, q), q, {-0.55, d * 1.35, -1.1}, 0.06, 0.05);
		Wheel(b, d < 0 ? "HauptradL" : "HauptradR", {-0.55, d * 1.35, -1.12}, 0.28, 0.18, MeshAnim::Gear, q);
	}
	return b.parts;
}
} // namespace

std::vector<MeshPart> BuildAircraftMesh(const AircraftSpec& a)
{
	switch (a.power)
	{
	case PowerKind::None: return Glider(a);
	case PowerKind::Jet: return Jet(a);
	default: return Prop(a);
	}
}
} // namespace hw
