#pragma once
#include "HwAircraft.h"
#include "HwGeo.h"
#include <functional>
#include <memory>
#include <string>

namespace hw
{
/** Steuereingaben. Vorzeichen aus Pilotensicht: + = rechts rollen, Nase hoch, Nase rechts. */
struct Controls
{
	double aileron = 0, elevator = 0, rudder = 0;
	double elevatorTrim = 0;
	double throttle = 0, mixture = 1;
	double flaps = 0, spoiler = 0;
	double brakeLeft = 0, brakeRight = 0;
	bool gearDown = true;
	bool ignition = true; // Zuendung (Kolben) bzw. Triebwerks-Hauptschalter (Jet)
	bool starter = false;
	bool fuelValve = true;
};

struct FlightState
{
	LatLon pos;
	double altM = 0;  // Hoehe im Bezugssystem des Gelaendes (bei Cesium: Ellipsoid)
	double aglM = 0;  // Raeder ueber Grund
	double rollDeg = 0, pitchDeg = 0, headingDeg = 0;
	double iasKt = 0, tasKt = 0, gsKt = 0, vsFpm = 0, mach = 0;
	double alphaDeg = 0, betaDeg = 0, nz = 1;
	double pDeg = 0, qDeg = 0, rDeg = 0; // Drehraten Grad/s
	double velNorthMs = 0, velEastMs = 0;
	double rpm = 0, n1 = 0, thrustN = 0;
	double fuelKg = 0, fuelFraction = 0, massKg = 0;
	double flapsPos = 0, gearPos = 1, spoilerPos = 0;
	double aileronPos = 0, elevatorPos = 0, rudderPos = 0;
	bool onGround = false, stalled = false, engineRunning = false, crashed = false;
	double timeS = 0;
};

struct StartConditions
{
	LatLon pos;
	double terrainM = 0;
	double altAglM = 0; // 0 = am Boden stehend
	double headingDeg = 0;
	double iasKt = 0;
	bool engineRunning = true;
	double fuelFraction = 0.7;
	double payloadKg = 0;
};

struct Atmosphere
{
	double windFromDeg = 0, windKt = 0; // Mittelwind auf Flughoehe
	double verticalMs = 0;              // + = Aufwind
	double turbulence = 0;              // 0..1
	double temperatureC = 15, pressureHpa = 1013.25;
	double fieldElevationM = 0;         // Hoehe, fuer die temperatureC gilt
};

struct Touchdown
{
	bool valid = false;
	double vsFpm = 0, iasKt = 0, rollDeg = 0, pitchDeg = 0, headingDeg = 0, peakG = 1;
	LatLon pos;
	double timeS = 0;
};

/** Kapselt JSBSim mit festem Zeitschritt (120 Hz) und Zwischenbild-Interpolation. */
class HIMMELSWEITCORE_API FlightModel
{
public:
	FlightModel();
	~FlightModel();
	FlightModel(const FlightModel&) = delete;
	FlightModel& operator=(const FlightModel&) = delete;

	/** dataRoot enthaelt die Ordner aircraft/ und engine/. */
	bool Load(const std::string& dataRoot, const AircraftSpec& spec, std::string* error = nullptr);
	bool Reset(const StartConditions& start);
	/** Rechnet deltaS weiter. Gibt false zurueck, wenn das Flugzeug zerstoert ist. */
	bool Advance(double deltaS);

	void SetControls(const Controls& c) { controls_ = c; }
	void SetAtmosphere(const Atmosphere& a) { atmo_ = a; }
	void SetTerrainElevation(double m) { terrainM_ = m; }
	void SetFuelFraction(double f);
	/** Wird vor jedem 120-Hz-Schritt gerufen (Autopilot, Steuerhilfe), damit Regler unabhaengig von der Bildrate sind. */
	std::function<Controls(const FlightState&, const Controls&, double dt)> controlFilter;

	/** Interpolierter Zustand fuer die Darstellung. */
	const FlightState& State() const { return shown_; }
	/** Letztes Aufsetzen seit Reset/ClearTouchdown. */
	const Touchdown& LastTouchdown() const { return touchdown_; }
	void ClearTouchdown() { touchdown_ = Touchdown(); }
	const std::string& CrashReason() const { return crashReason_; }
	const AircraftSpec& Spec() const { return spec_; }

	static constexpr double kStep = 1.0 / 120.0;

private:
	struct Impl;
	void StepOnce();
	void Read(FlightState& s) const;
	void Crash(const char* reason);

	std::unique_ptr<Impl> impl_;
	AircraftSpec spec_;
	Controls controls_;
	Atmosphere atmo_;
	FlightState prev_, cur_, shown_;
	Touchdown touchdown_;
	std::string crashReason_;
	double terrainM_ = 0, accumulator_ = 0, airborneS_ = 0, sinkFpm_ = 0, payloadKg_ = 0;
	double cgHeightM_ = 0;
	bool ready_ = false;
};
} // namespace hw
