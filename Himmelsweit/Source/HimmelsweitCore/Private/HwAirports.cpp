#include "HwAirports.h"
#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <limits>

namespace hw
{
namespace
{
std::vector<std::string> Split(const std::string& s, char sep)
{
	std::vector<std::string> out;
	size_t p = 0;
	for (;;)
	{
		const size_t q = s.find(sep, p);
		out.push_back(s.substr(p, q == std::string::npos ? q : q - p));
		if (q == std::string::npos) return out;
		p = q + 1;
	}
}
double Num(const std::string& s) { return std::strtod(s.c_str(), nullptr); }
std::string Lower(std::string s)
{
	for (auto& c : s)
		if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32);
	// deutsche Grossumlaute in UTF-8
	for (size_t i = 0; i + 1 < s.size(); ++i)
		if (static_cast<unsigned char>(s[i]) == 0xC3)
		{
			const unsigned char d = static_cast<unsigned char>(s[i + 1]);
			if (d >= 0x80 && d <= 0x9E && d != 0x97) s[i + 1] = static_cast<char>(d + 0x20);
		}
	return s;
}
int Cell(LatLon p)
{
	const int la = static_cast<int>(Clamp(std::floor(p.lat) + 90, 0, 179));
	const int lo = ((static_cast<int>(std::floor(p.lon)) + 180) % 360 + 360) % 360;
	return la * 360 + lo;
}
int SizeRank(char c) { return c == 'L' ? 2 : c == 'M' ? 1 : 0; }
} // namespace

bool AirportDb::Load(const std::string& text)
{
	airports_.clear();
	runways_.clear();
	grid_.assign(180 * 360, {});
	size_t p = 0;
	while (p < text.size())
	{
		size_t q = text.find('\n', p);
		if (q == std::string::npos) q = text.size();
		std::string line = text.substr(p, q - p);
		p = q + 1;
		if (!line.empty() && line.back() == '\r') line.pop_back();
		if (line.size() < 2 || line[0] == '#') continue;
		const auto f = Split(line, '\t');
		if (f[0] == "A" && f.size() >= 9)
		{
			Airport a;
			a.ident = f[1];
			a.size = f[2].empty() ? 'S' : f[2][0];
			a.name = f[3];
			a.city = f[4];
			a.country = f[5];
			a.pos = {Num(f[6]), Num(f[7])};
			a.elevM = Num(f[8]);
			a.firstRunway = static_cast<int>(runways_.size());
			grid_[static_cast<size_t>(Cell(a.pos))].push_back(static_cast<int>(airports_.size()));
			airports_.push_back(a);
		}
		else if (f[0] == "R" && f.size() >= 14 && !airports_.empty())
		{
			Runway r;
			r.nameA = f[1];
			r.nameB = f[2];
			r.a = {Num(f[3]), Num(f[4])};
			r.elevAM = Num(f[5]);
			r.b = {Num(f[6]), Num(f[7])};
			r.elevBM = Num(f[8]);
			r.widthM = Num(f[9]);
			r.surface = f[10] == "G" ? Surface::Grass : f[10] == "K" ? Surface::Gravel : f[10] == "W" ? Surface::Water : Surface::Paved;
			r.lighted = f[11] == "1";
			r.displacedAM = Num(f[12]);
			r.displacedBM = Num(f[13]);
			runways_.push_back(r);
			airports_.back().runwayCount++;
		}
	}
	return !airports_.empty();
}

int AirportDb::FindByIdent(const std::string& id) const
{
	for (size_t i = 0; i < airports_.size(); ++i)
		if (airports_[i].ident == id) return static_cast<int>(i);
	return -1;
}

int AirportDb::LongestRunway(const Airport& a) const
{
	int best = 0;
	double len = -1;
	for (int i = 0; i < a.runwayCount; ++i)
	{
		const double l = RunwayOf(a, i).LengthM();
		if (l > len) { len = l; best = i; }
	}
	return best;
}

std::vector<int> AirportDb::InRange(LatLon p, double maxM) const
{
	std::vector<int> out;
	const double dLat = maxM / 111000.0;
	const double cosLat = std::cos(Clamp(std::fabs(p.lat) + dLat, 0, 89.5) * kDegToRad);
	const double dLon = std::fmin(180.0, dLat / cosLat);
	const int la0 = static_cast<int>(std::floor(p.lat - dLat)), la1 = static_cast<int>(std::floor(p.lat + dLat));
	const int lo0 = static_cast<int>(std::floor(p.lon - dLon));
	const int span = std::min(359, static_cast<int>(std::floor(p.lon + dLon)) - lo0);
	for (int la = std::max(-90, la0); la <= std::min(89, la1); ++la)
		for (int k = 0; k <= span; ++k)
		{
			const int lo = ((lo0 + k + 180) % 360 + 360) % 360;
			for (int i : grid_[static_cast<size_t>((la + 90) * 360 + lo)])
				if (DistanceM(p, airports_[static_cast<size_t>(i)].pos) <= maxM) out.push_back(i);
		}
	std::sort(out.begin(), out.end(), [&](int x, int y) {
		return DistanceM(p, airports_[static_cast<size_t>(x)].pos) < DistanceM(p, airports_[static_cast<size_t>(y)].pos);
	});
	return out;
}

int AirportDb::Nearest(LatLon p, double maxM, char minSize) const
{
	if (airports_.empty()) return -1;
	for (int i : InRange(p, maxM))
		if (SizeRank(airports_[static_cast<size_t>(i)].size) >= SizeRank(minSize)) return i;
	return -1;
}

std::vector<int> AirportDb::Search(const std::string& text, int limit) const
{
	const std::string t = Lower(text);
	std::vector<std::pair<int, int>> hits;
	if (t.empty()) return {};
	for (size_t i = 0; i < airports_.size(); ++i)
	{
		const auto& a = airports_[i];
		const std::string id = Lower(a.ident), nm = Lower(a.name), ct = Lower(a.city);
		int score = -1;
		if (id == t) score = 100;
		else if (ct == t) score = 60;
		else if (id.rfind(t, 0) == 0) score = 50;
		else if (ct.rfind(t, 0) == 0 || nm.rfind(t, 0) == 0) score = 40;
		else if (nm.find(t) != std::string::npos || ct.find(t) != std::string::npos) score = 20;
		if (score >= 0) hits.push_back({score + SizeRank(a.size) * 8, static_cast<int>(i)});
	}
	std::stable_sort(hits.begin(), hits.end(), [](auto& x, auto& y) { return x.first > y.first; });
	std::vector<int> out;
	for (size_t i = 0; i < hits.size() && static_cast<int>(i) < limit; ++i) out.push_back(hits[i].second);
	return out;
}

// ---------------------------------------------------------------------------------------

void AirfieldTerrain::Build(const AirportDb& db, const Airport& a)
{
	origin_ = a.pos;
	fallback_ = a.elevM;
	patches_.clear();
	ready_ = false;
	for (int i = 0; i < a.runwayCount; ++i)
	{
		const Runway& r = db.RunwayOf(a, i);
		if (r.surface == Surface::Water) continue;
		const Vec2 p = ToLocal(origin_, r.a), q = ToLocal(origin_, r.b);
		RunwayPatch t;
		const double dx = q.x - p.x, dy = q.y - p.y, len = std::sqrt(dx * dx + dy * dy);
		if (len < 50) continue;
		t.mid = {(p.x + q.x) / 2, (p.y + q.y) / 2};
		t.along = {dx / len, dy / len};
		t.across = {t.along.y, -t.along.x}; // rechts der Bahnrichtung
		t.halfLength = len / 2;
		t.halfWidth = r.widthM / 2;
		t.marginEnd = kFlatEnd + kBlend;
		t.marginSide = kFlatSide - t.halfWidth + kBlend;
		const double halfL = t.halfLength + t.marginEnd, halfW = t.halfWidth + t.marginSide;
		t.nAlong = std::max(12, static_cast<int>(std::ceil(2 * halfL / 45.0))) + 1;
		t.nAcross = 13;
		for (int u = 0; u < t.nAlong; ++u)
			for (int v = 0; v < t.nAcross; ++v)
			{
				const double s = Lerp(-halfL, halfL, static_cast<double>(u) / (t.nAlong - 1));
				const double w = Lerp(-halfW, halfW, static_cast<double>(v) / (t.nAcross - 1));
				t.grid.push_back({t.mid.x + t.along.x * s + t.across.x * w, t.mid.y + t.along.y * s + t.across.y * w});
			}
		patches_.push_back(std::move(t));
	}
}

std::vector<LatLon> AirfieldTerrain::SamplePoints() const
{
	std::vector<LatLon> out;
	for (const auto& t : patches_)
		for (const auto& g : t.grid) out.push_back(FromLocal(origin_, g));
	return out;
}

double AirfieldTerrain::BlendAt(Vec2 p) const
{
	double best = 1.0;
	for (const auto& t : patches_)
	{
		const double dx = p.x - t.mid.x, dy = p.y - t.mid.y;
		const double s = std::fabs(dx * t.along.x + dy * t.along.y) - t.halfLength - kFlatEnd;
		const double w = std::fabs(dx * t.across.x + dy * t.across.y) - kFlatSide;
		best = std::fmin(best, SmoothStep(0.0, kBlend, std::fmax(s, w)));
	}
	return best;
}

void AirfieldTerrain::SetSamples(const std::vector<double>& h)
{
	// Kleinste-Quadrate-Ebene durch alle Punkte nahe der Bahnen; Ausreisser (Gebaeude, Baeume) werden im zweiten Durchgang verworfen
	struct Pt { Vec2 p; double z; };
	std::vector<Pt> pts;
	std::vector<double> valid;
	size_t k = 0;
	for (auto& t : patches_)
	{
		t.terrain.assign(t.grid.size(), std::numeric_limits<double>::quiet_NaN());
		for (size_t i = 0; i < t.grid.size(); ++i, ++k)
		{
			if (k < h.size()) t.terrain[i] = h[k];
			if (!std::isfinite(t.terrain[i])) continue;
			if (BlendAt(t.grid[i]) <= 0.0) pts.push_back({t.grid[i], t.terrain[i]});
			valid.push_back(t.terrain[i]);
		}
	}
	planeX_ = planeY_ = 0;
	planeZ_ = fallback_;
	if (!valid.empty())
	{
		std::nth_element(valid.begin(), valid.begin() + static_cast<long>(valid.size() / 2), valid.end());
		planeZ_ = valid[valid.size() / 2];
	}
	for (int pass = 0; pass < 2 && pts.size() >= 6; ++pass)
	{
		double sx = 0, sy = 0, sz = 0, n = 0;
		for (auto& p : pts)
			if (pass == 0 || std::fabs(p.z - PlaneHeight(p.p)) < 12) { sx += p.p.x; sy += p.p.y; sz += p.z; n += 1; }
		if (n < 6) break;
		const double mx = sx / n, my = sy / n, mz = sz / n;
		double xx = 1, yy = 1, xy = 0, xz = 0, yz = 0;
		for (auto& p : pts)
		{
			if (pass == 1 && std::fabs(p.z - PlaneHeight(p.p)) >= 12) continue;
			const double x = p.p.x - mx, y = p.p.y - my, z = p.z - mz;
			xx += x * x; yy += y * y; xy += x * y; xz += x * z; yz += y * z;
		}
		// Leichte Regularisierung: bei nur einer Bahn ist die Querneigung schlecht bestimmt
		xx *= 1.02; yy *= 1.02;
		const double det = xx * yy - xy * xy;
		double gx = 0, gy = 0;
		if (det > 1e-6) { gx = (xz * yy - yz * xy) / det; gy = (yz * xx - xz * xy) / det; }
		const double g = std::sqrt(gx * gx + gy * gy);
		if (g > kMaxSlope) { gx *= kMaxSlope / g; gy *= kMaxSlope / g; }
		planeX_ = gx; planeY_ = gy;
		planeZ_ = mz - gx * mx - gy * my;
	}
	for (auto& t : patches_)
	{
		t.height.resize(t.grid.size());
		for (size_t i = 0; i < t.grid.size(); ++i)
		{
			const double plane = PlaneHeight(t.grid[i]);
			if (!std::isfinite(t.terrain[i])) t.terrain[i] = plane;
			t.height[i] = Lerp(plane, t.terrain[i], BlendAt(t.grid[i]));
		}
	}
	ready_ = !patches_.empty();
}

bool AirfieldTerrain::HeightAt(LatLon p, double& out) const
{
	if (!ready_) return false;
	const Vec2 v = ToLocal(origin_, p);
	double bestBlend = 2;
	for (const auto& t : patches_)
	{
		const double halfL = t.halfLength + t.marginEnd, halfW = t.halfWidth + t.marginSide;
		const double dx = v.x - t.mid.x, dy = v.y - t.mid.y;
		const double s = dx * t.along.x + dy * t.along.y, w = dx * t.across.x + dy * t.across.y;
		if (std::fabs(s) > halfL || std::fabs(w) > halfW) continue;
		const double b = BlendAt(v);
		if (b >= bestBlend) continue;
		bestBlend = b;
		if (b <= 0) { out = PlaneHeight(v); return true; }
		const double fu = (s + halfL) / (2 * halfL) * (t.nAlong - 1), fv = (w + halfW) / (2 * halfW) * (t.nAcross - 1);
		const int u = std::min(static_cast<int>(fu), t.nAlong - 2), q = std::min(static_cast<int>(fv), t.nAcross - 2);
		const auto H = [&](int a, int c) { return t.height[static_cast<size_t>(a * t.nAcross + c)]; };
		out = Lerp(Lerp(H(u, q), H(u, q + 1), fv - q), Lerp(H(u + 1, q), H(u + 1, q + 1), fv - q), fu - u);
	}
	return bestBlend < 2;
}

// ---------------------------------------------------------------------------------------

std::vector<RunwayLight> BuildLights(const Runway& r, LatLon origin)
{
	std::vector<RunwayLight> out;
	const Vec2 a = ToLocal(origin, r.a), b = ToLocal(origin, r.b);
	const double len = std::sqrt((b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y));
	if (len < 50) return out;
	const Vec2 u{(b.x - a.x) / len, (b.y - a.y) / len}, v{u.y, -u.x};
	const auto add = [&](double s, double w, LightKind k) { out.push_back({{a.x + u.x * s + v.x * w, a.y + u.y * s + v.y * w}, k}); };
	const double edge = r.widthM / 2 + 1.5;
	const int n = std::max(2, static_cast<int>(std::round(len / 60)));
	for (int i = 1; i < n; ++i)
	{
		const double s = len * i / n;
		for (double side : {-edge, edge}) add(s, side, LightKind::EdgeWhite);
	}
	const int across = std::max(4, static_cast<int>(r.widthM / 5));
	for (int i = 0; i <= across; ++i)
	{
		const double w = Lerp(-edge, edge, static_cast<double>(i) / across);
		add(-1.0, w, LightKind::ThresholdGreen);
		add(1.0, w, LightKind::EndRed);
		add(len + 1.0, w, LightKind::ThresholdGreen);
		add(len - 1.0, w, LightKind::EndRed);
	}
	if (len > 1500) // Anflugbefeuerung an groesseren Bahnen (nur auf der geglaetteten Flaeche)
		for (int i = 1; i <= 3; ++i)
			for (int j = -2; j <= 2; ++j)
			{
				add(-30.0 * i, j * 2.0, LightKind::ApproachWhite);
				add(len + 30.0 * i, j * 2.0, LightKind::ApproachWhite);
			}
	return out;
}

std::vector<Marking> BuildMarkings(const Runway& r)
{
	std::vector<Marking> m;
	if (r.surface != Surface::Paved) return m;
	const double len = r.LengthM(), hw = r.widthM / 2;
	for (double s = 90; s + 30 < len - 90; s += 50) m.push_back({s, s + 30, -0.45, 0.45});
	const int stripes = std::max(2, static_cast<int>(hw / 3.6));
	for (int end = 0; end < 2; ++end)
	{
		const auto put = [&](double s0, double s1, double w0, double w1) {
			if (end == 0) m.push_back({s0, s1, w0, w1});
			else m.push_back({len - s1, len - s0, w0, w1});
		};
		const double off = end == 0 ? r.displacedAM : r.displacedBM;
		if (off + 60 > len / 2) continue;
		for (int i = 0; i < stripes; ++i)
		{
			const double w = 1.0 + i * 3.4;
			if (w + 1.8 > hw) break;
			put(off + 6, off + 36, w, w + 1.8);
			put(off + 6, off + 36, -w - 1.8, -w);
		}
		if (len > 1200 && hw > 10)
		{
			put(off + 300, off + 345, hw * 0.35, hw * 0.35 + 5); // Zielpunkt
			put(off + 300, off + 345, -hw * 0.35 - 5, -hw * 0.35);
		}
	}
	if (len > 1200)
	{
		m.push_back({0, len, -hw + 0.4, -hw + 1.3});
		m.push_back({0, len, hw - 1.3, hw - 0.4});
	}
	return m;
}

int PapiWhite(double g)
{
	return (g > 2.5) + (g > 2.83) + (g > 3.17) + (g > 3.5);
}

int BestRunway(const AirportDb& db, const Airport& a, double from, double kt, bool& endB)
{
	int best = 0;
	double score = -1e9;
	endB = false;
	for (int i = 0; i < a.runwayCount; ++i)
	{
		const Runway& r = db.RunwayOf(a, i);
		if (r.surface == Surface::Water) continue;
		const double len = std::fmin(r.LengthM(), 3000) / 100.0;
		for (int e = 0; e < 2; ++e)
		{
			const double head = kt * std::cos((r.HeadingA() + e * 180 - from) * kDegToRad);
			const double sc = head * 1.5 + len;
			if (sc > score + 1e-9) { score = sc; best = i; endB = e == 1; }
		}
	}
	return best;
}
} // namespace hw
