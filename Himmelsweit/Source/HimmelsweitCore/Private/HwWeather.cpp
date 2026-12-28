#include "HwWeather.h"
#include <cmath>
#include <cstdio>
#include <cstdlib>

namespace hw
{
std::string OpenMeteoUrl(LatLon p)
{
	char b[640];
	// Nur gerundete Position senden: reicht fuer Wetter und bleibt cachefreundlich
	std::snprintf(b, sizeof b,
		"https://api.open-meteo.com/v1/forecast?latitude=%.2f&longitude=%.2f"
		"&current=temperature_2m,dew_point_2m,precipitation,weather_code,cloud_cover,pressure_msl,"
		"wind_speed_10m,wind_direction_10m,wind_gusts_10m,visibility&wind_speed_unit=kn&timezone=auto",
		p.lat, p.lon);
	std::string s(b);
	return s;
}

namespace
{
bool Field(const std::string& j, size_t from, size_t to, const char* key, double& out)
{
	const std::string k = std::string("\"") + key + "\"";
	size_t p = j.find(k, from);
	if (p == std::string::npos || p >= to) return false;
	p = j.find_first_not_of(" \t\r\n:", p + k.size());
	if (p == std::string::npos || p >= to) return false;
	char* end = nullptr;
	const double v = std::strtod(j.c_str() + p, &end);
	if (end == j.c_str() + p || !std::isfinite(v)) return false; // z. B. null
	out = v;
	return true;
}
} // namespace

bool ParseOpenMeteo(const std::string& j, WeatherReport& out)
{
	const size_t p = j.find("\"current\"");
	if (p == std::string::npos) return false;
	const size_t open = j.find('{', p), close = open == std::string::npos ? open : j.find('}', open);
	if (close == std::string::npos) return false;
	WeatherReport r;
	if (!Field(j, open, close, "temperature_2m", r.temperatureC) || !Field(j, open, close, "wind_speed_10m", r.windKt)) return false;
	r.dewPointC = r.temperatureC - 6;
	r.gustKt = r.windKt;
	double cover = 30, code = 1, offset = 0;
	Field(j, open, close, "dew_point_2m", r.dewPointC);
	Field(j, open, close, "precipitation", r.precipitationMm);
	Field(j, open, close, "weather_code", code);
	Field(j, open, close, "cloud_cover", cover);
	Field(j, open, close, "pressure_msl", r.pressureHpa);
	Field(j, open, close, "wind_direction_10m", r.windFromDeg);
	Field(j, open, close, "wind_gusts_10m", r.gustKt);
	Field(j, open, close, "visibility", r.visibilityM);
	Field(j, 0, j.size(), "utc_offset_seconds", offset);
	r.cloudCover = Clamp(cover / 100, 0, 1);
	r.code = static_cast<int>(code);
	r.utcOffsetH = offset / 3600;
	r.gustKt = std::fmax(r.gustKt, r.windKt);
	r.valid = true;
	out = r;
	return true;
}

WeatherReport MakePreset(WeatherPreset p)
{
	WeatherReport r;
	r.valid = true;
	const auto set = [&](double t, double d, double w, double g, double c, double v, double mm, int code, double hpa) {
		r.temperatureC = t; r.dewPointC = d; r.windKt = w; r.gustKt = g; r.cloudCover = c; r.visibilityM = v;
		r.precipitationMm = mm; r.code = code; r.pressureHpa = hpa;
	};
	switch (p)
	{
	case WeatherPreset::Clear: set(20, 6, 4, 6, 0.03, 60000, 0, 0, 1022); break;
	case WeatherPreset::Fair: set(18, 8, 8, 13, 0.35, 40000, 0, 2, 1016); break;
	case WeatherPreset::Overcast: set(12, 8, 10, 16, 0.95, 15000, 0, 3, 1009); break;
	case WeatherPreset::Rain: set(10, 8, 14, 22, 1.0, 6000, 3.5, 63, 1002); break;
	case WeatherPreset::Snow: set(-3, -4.5, 9, 14, 1.0, 2500, 1.5, 73, 1005); break;
	case WeatherPreset::Storm: set(19, 16, 20, 38, 1.0, 5000, 9, 95, 996); break;
	}
	return r;
}

WeatherState Interpret(const WeatherReport& r)
{
	WeatherState w;
	const int c = r.code;
	const bool snowCode = (c >= 71 && c <= 77) || c == 85 || c == 86;
	const bool rainCode = (c >= 51 && c <= 67) || (c >= 80 && c <= 82) || c >= 95;
	const double strength = Clamp(std::sqrt(std::fmax(r.precipitationMm, 0.0) / 10.0), 0, 1);
	if (snowCode) w.snow = std::fmax(0.25, strength);
	else if (rainCode || r.precipitationMm > 0.05)
	{
		if (r.temperatureC < 0.5 && c < 95) w.snow = std::fmax(0.2, strength);
		else w.rain = std::fmax(0.15, strength);
	}
	w.thunder = c >= 95;
	w.cloudCover = w.rain + w.snow > 0 ? std::fmax(r.cloudCover, 0.75) : r.cloudCover;
	// Kondensationsniveau: rund 125 m je Grad Spreizung
	w.cloudBaseM = Clamp(125.0 * std::fmax(0.0, r.temperatureC - r.dewPointC), 150, 4000);
	w.cloudTopM = w.cloudBaseM + (w.thunder ? 8000 : 600 + 1800 * w.cloudCover);
	w.cloudDensity = Clamp(0.25 + 0.5 * w.cloudCover + (w.thunder ? 0.35 : 0) + 0.2 * w.rain, 0, 1);
	w.visibilityM = Clamp(r.visibilityM, 100, 80000);
	w.fog = Clamp(1.0 - std::log10(w.visibilityM / 200.0) / std::log10(50000.0 / 200.0), 0, 1);
	w.turbulence = Clamp((r.gustKt - r.windKt) / 40.0 + r.windKt / 90.0 + (w.thunder ? 0.4 : 0), 0, 1);
	if (w.turbulence < 0.08) w.turbulence = 0;
	if (w.thunder) w.text = "Gewitter";
	else if (w.snow > 0) w.text = w.snow > 0.5 ? "Starker Schneefall" : "Schneefall";
	else if (w.rain > 0) w.text = w.rain > 0.5 ? "Starker Regen" : "Regen";
	else if (c == 45 || c == 48 || w.visibilityM < 1000) w.text = "Nebel";
	else if (w.cloudCover > 0.85) w.text = "Bedeckt";
	else if (w.cloudCover > 0.5) w.text = "Bewölkt";
	else if (w.cloudCover > 0.12) w.text = "Leicht bewölkt";
	else w.text = "Klar";
	return w;
}

WeatherState Blend(const WeatherState& a, const WeatherState& b, double t)
{
	t = Clamp(t, 0, 1);
	WeatherState r = b;
	r.cloudCover = Lerp(a.cloudCover, b.cloudCover, t);
	r.cloudBaseM = Lerp(a.cloudBaseM, b.cloudBaseM, t);
	r.cloudTopM = Lerp(a.cloudTopM, b.cloudTopM, t);
	r.cloudDensity = Lerp(a.cloudDensity, b.cloudDensity, t);
	r.rain = Lerp(a.rain, b.rain, t);
	r.snow = Lerp(a.snow, b.snow, t);
	r.fog = Lerp(a.fog, b.fog, t);
	r.turbulence = Lerp(a.turbulence, b.turbulence, t);
	r.visibilityM = Lerp(a.visibilityM, b.visibilityM, t);
	return r;
}

Atmosphere AtmosphereAt(const WeatherReport& r, const WeatherState& w, double agl, double elev, LatLon pos, double t, double sun)
{
	Atmosphere a;
	const double h = Clamp(agl, 2, 1500);
	// Bodenreibung: Potenzgesetz mit Exponent 1/7, Rechtsdrehung bis 25 Grad mit der Hoehe
	const double shear = std::pow(h / 10.0, 1.0 / 7.0);
	const double gust = (r.gustKt - r.windKt) * 0.5 * (0.6 * std::sin(t * 0.37) + 0.4 * std::sin(t * 1.13 + 1.7));
	a.windKt = std::fmax(0.0, r.windKt * shear + gust);
	a.windFromDeg = Wrap360(r.windFromDeg + 25.0 * SmoothStep(10, 1000, agl) + 4.0 * std::sin(t * 0.11));
	a.temperatureC = r.temperatureC;
	a.pressureHpa = r.pressureHpa;
	a.fieldElevationM = elev;
	a.turbulence = w.turbulence * (agl < 600 ? 1.0 : w.thunder ? 1.0 : 0.5);
	// Thermik: ortsfestes Muster aus Aufwindschlaeuchen, tagsueber und bei wenig Bewoelkung
	const double strength = SmoothStep(8, 40, sun) * (1.0 - SmoothStep(0.6, 0.95, w.cloudCover)) * (w.rain + w.snow > 0 ? 0 : 1) *
							Clamp((r.temperatureC - 5) / 15, 0, 1) * 3.5;
	if (strength > 0.05 && agl > 40)
	{
		const double x = pos.lon * 111320 * std::cos(pos.lat * kDegToRad), y = pos.lat * 110540;
		const double cell = 2200;
		const double cx = std::floor(x / cell), cy = std::floor(y / cell);
		double up = -0.12 * strength;
		for (int i = -1; i <= 1; ++i)
			for (int k = -1; k <= 1; ++k)
			{
				const double gx = cx + i, gy = cy + k;
				double s1 = std::sin(gx * 127.1 + gy * 311.7) * 43758.5453, s2 = std::sin(gx * 269.5 + gy * 183.3) * 43758.5453;
				s1 -= std::floor(s1); s2 -= std::floor(s2);
				const double dx = x - (gx + 0.2 + 0.6 * s1) * cell, dy = y - (gy + 0.2 + 0.6 * s2) * cell;
				const double radius = 180 + 160 * s2;
				up += strength * (0.5 + 0.5 * s1) * std::exp(-(dx * dx + dy * dy) / (radius * radius));
			}
		const double top = std::fmax(w.cloudBaseM, 500);
		a.verticalMs = up * SmoothStep(40, 250, agl) * (1.0 - SmoothStep(top * 0.85, top * 1.05, agl));
	}
	if (w.thunder && agl > 60) a.verticalMs += 3.0 * std::sin(t * 0.23) * std::sin(t * 0.071 + 0.5);
	return a;
}

SunPosition ComputeSun(double unixUtc, LatLon p)
{
	const double d = unixUtc / 86400.0 - 10957.5; // Tage seit J2000.0
	const double g = (357.529 + 0.98560028 * d) * kDegToRad;
	const double q = 280.459 + 0.98564736 * d;
	const double L = (q + 1.915 * std::sin(g) + 0.020 * std::sin(2 * g)) * kDegToRad;
	const double e = (23.439 - 0.00000036 * d) * kDegToRad;
	const double ra = std::atan2(std::cos(e) * std::sin(L), std::cos(L));
	const double dec = std::asin(std::sin(e) * std::sin(L));
	const double gmst = 280.46061837 + 360.98564736629 * d;
	const double ha = (gmst + p.lon) * kDegToRad - ra;
	const double la = p.lat * kDegToRad;
	SunPosition s;
	s.elevationDeg = std::asin(std::sin(la) * std::sin(dec) + std::cos(la) * std::cos(dec) * std::cos(ha)) * kRadToDeg;
	s.azimuthDeg = Wrap360(std::atan2(-std::sin(ha), std::tan(dec) * std::cos(la) - std::sin(la) * std::cos(ha)) * kRadToDeg);
	return s;
}
} // namespace hw
