#pragma once
#include "HwFlightModel.h"

namespace hw
{
struct AutopilotTargets
{
	bool master = false;
	bool heading = false, altitude = false, speed = false;
	double headingDeg = 0, altitudeM = 1000, speedKt = 100;
};

/** Hoehe, Kurs und Geschwindigkeit halten. Ausgeschaltete Kanaele bleiben beim Piloten. */
class HIMMELSWEITCORE_API Autopilot
{
public:
	AutopilotTargets targets;
	void Reset(const FlightState& s);
	/** Uebernimmt beim Einschalten die aktuellen Werte stossfrei. */
	void Engage(const FlightState& s, bool on);
	Controls Update(const FlightState& s, const Controls& pilot, const AircraftSpec& a, double dt);

private:
	double pitchTarget_ = 0, pitchI_ = 0, throttle_ = 0, vsTarget_ = 0;
	bool wasActive_ = false;
};

/** Einsteiger-Modus: Knueppel gibt Schraeglage und Steigwinkel vor, Abriss und Ueberziehen werden verhindert. */
class HIMMELSWEITCORE_API BeginnerAssist
{
public:
	void Reset(const FlightState& s);
	Controls Update(const FlightState& s, const Controls& pilot, const AircraftSpec& a, double dt);

private:
	double pitchTarget_ = 0, pitchI_ = 0, bankTarget_ = 0;
};

/** Gemeinsame innere Regler (Schraeglage und Laengsneigung). */
HIMMELSWEITCORE_API double BankToAileron(const FlightState& s, const AircraftSpec& a, double bankDeg);
HIMMELSWEITCORE_API double PitchToElevator(const FlightState& s, const AircraftSpec& a, double pitchDeg, double& integral, double dt);
} // namespace hw
