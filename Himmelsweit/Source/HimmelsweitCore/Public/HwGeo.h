#pragma once
#include "HwApi.h"

namespace hw
{
struct LatLon
{
	double lat = 0.0;
	double lon = 0.0;
};
struct Vec2
{
	double x = 0.0; // Ost (m)
	double y = 0.0; // Nord (m)
};

HIMMELSWEITCORE_API double DistanceM(LatLon a, LatLon b);
HIMMELSWEITCORE_API double BearingDeg(LatLon from, LatLon to);
HIMMELSWEITCORE_API LatLon Destination(LatLon from, double bearingDeg, double distM);
/** Lokale Tangentialebene (WGS84-Kruemmungsradien), bis ca. 20 km genau genug. */
HIMMELSWEITCORE_API Vec2 ToLocal(LatLon origin, LatLon p);
HIMMELSWEITCORE_API LatLon FromLocal(LatLon origin, Vec2 v);
HIMMELSWEITCORE_API double Wrap360(double deg);
/** Kleinste Differenz (ziel - ist) im Bereich -180..180. */
HIMMELSWEITCORE_API double AngleDiff(double target, double actual);
} // namespace hw
