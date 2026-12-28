#include "HwGeo.h"
#include <cmath>

namespace hw
{
namespace
{
constexpr double kEarthR = 6371008.8;
void Radii(double latDeg, double& north, double& east)
{
	constexpr double a = 6378137.0, e2 = 6.69437999014e-3;
	const double s = std::sin(latDeg * kDegToRad);
	const double w = 1.0 - e2 * s * s;
	north = a * (1.0 - e2) / (w * std::sqrt(w));
	east = a / std::sqrt(w) * std::cos(latDeg * kDegToRad);
	if (east < 1.0) east = 1.0;
}
double WrapLon(double lon)
{
	lon = std::fmod(lon + 180.0, 360.0);
	if (lon < 0) lon += 360.0;
	return lon - 180.0;
}
} // namespace

double DistanceM(LatLon a, LatLon b)
{
	const double dLat = (b.lat - a.lat) * kDegToRad, dLon = (b.lon - a.lon) * kDegToRad;
	const double s1 = std::sin(dLat / 2), s2 = std::sin(dLon / 2);
	const double h = s1 * s1 + std::cos(a.lat * kDegToRad) * std::cos(b.lat * kDegToRad) * s2 * s2;
	return 2.0 * kEarthR * std::asin(std::sqrt(Clamp(h, 0.0, 1.0)));
}

double BearingDeg(LatLon a, LatLon b)
{
	const double la1 = a.lat * kDegToRad, la2 = b.lat * kDegToRad, d = (b.lon - a.lon) * kDegToRad;
	return Wrap360(std::atan2(std::sin(d) * std::cos(la2),
						 std::cos(la1) * std::sin(la2) - std::sin(la1) * std::cos(la2) * std::cos(d)) *
				   kRadToDeg);
}

LatLon Destination(LatLon f, double brg, double dist)
{
	const double d = dist / kEarthR, b = brg * kDegToRad, la = f.lat * kDegToRad;
	const double la2 = std::asin(std::sin(la) * std::cos(d) + std::cos(la) * std::sin(d) * std::cos(b));
	const double lo2 = f.lon * kDegToRad + std::atan2(std::sin(b) * std::sin(d) * std::cos(la), std::cos(d) - std::sin(la) * std::sin(la2));
	return {la2 * kRadToDeg, WrapLon(lo2 * kRadToDeg)};
}

Vec2 ToLocal(LatLon o, LatLon p)
{
	double n, e;
	Radii(o.lat, n, e);
	return {WrapLon(p.lon - o.lon) * kDegToRad * e, (p.lat - o.lat) * kDegToRad * n};
}

LatLon FromLocal(LatLon o, Vec2 v)
{
	double n, e;
	Radii(o.lat, n, e);
	return {o.lat + v.y / n * kRadToDeg, WrapLon(o.lon + v.x / e * kRadToDeg)};
}

double Wrap360(double d)
{
	d = std::fmod(d, 360.0);
	return d < 0 ? d + 360.0 : d;
}

double AngleDiff(double t, double a)
{
	const double d = Wrap360(t - a);
	return d > 180.0 ? d - 360.0 : d;
}
} // namespace hw
