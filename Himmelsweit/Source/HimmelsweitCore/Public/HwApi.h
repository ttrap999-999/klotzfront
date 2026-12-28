// Himmelsweit - engine-freier Kern. Keine Unreal-Header in diesem Modul (ausser HimmelsweitCoreModule.cpp),
// damit alles ausserhalb des Editors gebaut und getestet werden kann (siehe Tests/).
#pragma once

#ifndef HIMMELSWEITCORE_API
#define HIMMELSWEITCORE_API
#endif

#if defined(_MSC_VER)
#pragma warning(disable : 4251) // std-Typen in exportierten Klassen: beide Module nutzen dieselbe Laufzeit
#endif

namespace hw
{
constexpr double kPi = 3.14159265358979323846;
constexpr double kDegToRad = kPi / 180.0;
constexpr double kRadToDeg = 180.0 / kPi;
constexpr double kFtToM = 0.3048;
constexpr double kMToFt = 1.0 / 0.3048;
constexpr double kKtToMs = 0.514444;
constexpr double kMsToKt = 1.0 / 0.514444;
constexpr double kLbToKg = 0.45359237;
constexpr double kNmToM = 1852.0;

inline double Clamp(double v, double lo, double hi) { return v < lo ? lo : (v > hi ? hi : v); }
inline double Lerp(double a, double b, double t) { return a + (b - a) * t; }
inline double SmoothStep(double e0, double e1, double x)
{
	const double t = Clamp((x - e0) / (e1 - e0), 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}
} // namespace hw
