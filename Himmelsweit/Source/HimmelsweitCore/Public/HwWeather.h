#pragma once
#include "HwFlightModel.h"
#include <string>

namespace hw
{
struct WeatherReport
{
	bool valid = false;
	double temperatureC = 15, dewPointC = 8, pressureHpa = 1013.25;
	double windFromDeg = 270, windKt = 5, gustKt = 8;
	double cloudCover = 0.3;       // 0..1
	double visibilityM = 30000;
	double precipitationMm = 0;    // je Stunde
	int code = 1;                  // WMO-Wettercode
	double utcOffsetH = 0;
};

enum class WeatherPreset { Clear, Fair, Overcast, Rain, Snow, Storm };

/** Alles, was Grafik und Physik aus einem Bericht brauchen. */
struct WeatherState
{
	double cloudCover = 0.3, cloudBaseM = 1500, cloudTopM = 3000, cloudDensity = 0.5;
	double rain = 0, snow = 0;     // 0..1
	bool thunder = false;
	double fog = 0;                // 0..1
	double turbulence = 0;         // 0..1
	double visibilityM = 30000;
	std::string text;
};

HIMMELSWEITCORE_API std::string OpenMeteoUrl(LatLon p);
/** Liest den Block "current" einer Open-Meteo-Antwort. */
HIMMELSWEITCORE_API bool ParseOpenMeteo(const std::string& json, WeatherReport& out);
HIMMELSWEITCORE_API WeatherReport MakePreset(WeatherPreset p);
HIMMELSWEITCORE_API WeatherState Interpret(const WeatherReport& r);
/** Gleitender Uebergang zwischen zwei Zustaenden. */
HIMMELSWEITCORE_API WeatherState Blend(const WeatherState& a, const WeatherState& b, double t);
/** Wind, Boeen, Thermik und Turbulenz an der Flugzeugposition. */
HIMMELSWEITCORE_API Atmosphere AtmosphereAt(const WeatherReport& r, const WeatherState& w, double aglM, double fieldElevM,
	LatLon pos, double timeS, double sunElevationDeg);

struct SunPosition { double elevationDeg = 0, azimuthDeg = 0; };
/** unixUtc: Sekunden seit 1970 (UTC). */
HIMMELSWEITCORE_API SunPosition ComputeSun(double unixUtc, LatLon p);
} // namespace hw
