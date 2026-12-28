#include "HwAircraft.h"

namespace hw
{
const std::vector<AircraftSpec>& AllAircraft()
{
	static const std::vector<AircraftSpec> list = [] {
		std::vector<AircraftSpec> v;
		AircraftSpec a;
		a.id = "wolkenreiter";
		a.name = "Wolkenreiter W1";
		a.description = "Gutmütiger viersitziger Hochdecker mit 180 PS. Ideal zum Lernen.";
		v.push_back(a);

		AircraftSpec g;
		g.id = "stillwind";
		g.name = "Stillwind S15";
		g.description = "Einsitziges Segelflugzeug mit 15 m Spannweite. Startet in der Luft nach dem Schlepp.";
		g.power = PowerKind::None;
		g.hasSpoiler = true;
		g.hasFlaps = false;
		g.hasAutopilot = false;
		g.vs0 = g.vs1 = 36; g.vr = 42; g.vClimb = 50; g.vApp = 52; g.vCruise = 60; g.vne = 135;
		g.maxG = 5.3; g.payloadKg = 20; g.price = 28000; g.requiredLicense = 1;
		g.kRoll = 0.03; g.kRollRate = 0.01; g.kPitch = 0.05; g.kPitchRate = 0.02;
		g.eyeX = 0.55; g.eyeY = 0.0; g.eyeZ = 0.42;
		v.push_back(g);

		AircraftSpec j;
		j.id = "blitzfalk";
		j.name = "Blitzfalk J2";
		j.description = "Zweisitziger leichter Jet mit Einziehfahrwerk. Schnell, verlangt Voraussicht.";
		j.power = PowerKind::Jet;
		j.retractableGear = true;
		j.hasSpoiler = true;
		j.vs0 = 80; j.vs1 = 95; j.vr = 100; j.vClimb = 180; j.vApp = 115; j.vCruise = 260; j.vne = 420;
		j.maxG = 7.5; j.maxTouchdownFpm = 1000; j.payloadKg = 400; j.price = 240000; j.requiredLicense = 2;
		j.kRoll = 0.012; j.kRollRate = 0.004; j.kPitch = 0.035; j.kPitchRate = 0.02; j.kPitchI = 0.015;
		j.maxClimbFpm = 2500; j.maxDescentFpm = 2000;
		j.eyeX = 1.6; j.eyeY = 0.0; j.eyeZ = 0.85;
		v.push_back(j);
		return v;
	}();
	return list;
}

const AircraftSpec& FindAircraft(const std::string& id)
{
	for (const auto& a : AllAircraft())
		if (a.id == id) return a;
	return AllAircraft().front();
}
} // namespace hw
