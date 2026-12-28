#pragma once
#include "HwApi.h"
#include <string>
#include <vector>

namespace hw
{
enum class PowerKind { None, Piston, Jet };

/** Kenndaten eines Flugzeugs. Die Flugphysik selbst steht in Content/Flugdaten/aircraft/<id>/<id>.xml. */
struct AircraftSpec
{
	std::string id, name, description;
	PowerKind power = PowerKind::Piston;
	bool retractableGear = false;
	bool hasSpoiler = false;
	bool hasFlaps = true;
	bool hasAutopilot = true;
	double vs0 = 45, vs1 = 50, vr = 55, vClimb = 75, vApp = 65, vCruise = 115, vne = 160; // Knoten (IAS)
	double maxG = 4.5, maxTouchdownFpm = 900;
	double payloadKg = 250;
	int price = 0;
	int requiredLicense = 0; // 0 keine, 1 Privatpilot, 2 Berufspilot
	// Regler-Verstaerkungen bei vCruise
	double kRoll = 0.02, kRollRate = 0.006, kPitch = 0.05, kPitchRate = 0.02, kPitchI = 0.02;
	double maxClimbFpm = 700, maxDescentFpm = 700;
	// Augpunkt des Piloten relativ zum Schwerpunkt (m; vorne, rechts, oben)
	double eyeX = 0.3, eyeY = -0.28, eyeZ = 0.55;
};

HIMMELSWEITCORE_API const std::vector<AircraftSpec>& AllAircraft();
/** Liefert das Flugzeug oder das erste als Rueckfall. */
HIMMELSWEITCORE_API const AircraftSpec& FindAircraft(const std::string& id);
} // namespace hw
