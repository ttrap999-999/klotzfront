#include "HwAutopilot.h"
#include <cmath>

namespace hw
{
namespace
{
/** Ruderwirkung waechst mit dem Staudruck, deshalb Verstaerkung entsprechend verringern. */
double SpeedScale(const FlightState& s, const AircraftSpec& a)
{
	const double r = a.vCruise / std::fmax(s.iasKt, a.vs0 * 0.8);
	return Clamp(r * r, 0.3, 4.0);
}
double Approach(double v, double target, double step) { return v + Clamp(target - v, -step, step); }
} // namespace

double BankToAileron(const FlightState& s, const AircraftSpec& a, double bank)
{
	return Clamp((a.kRoll * AngleDiff(bank, s.rollDeg) - a.kRollRate * s.pDeg) * SpeedScale(s, a), -1, 1);
}

double PitchToElevator(const FlightState& s, const AircraftSpec& a, double pitch, double& integral, double dt)
{
	const double k = SpeedScale(s, a), err = pitch - s.pitchDeg;
	const double pd = (a.kPitch * err - a.kPitchRate * s.qDeg) * k;
	const double out = pd + integral;
	// Integrator nur laufen lassen, solange das Ruder nicht am Anschlag steht
	if (std::fabs(out) < 0.95 || out * err < 0) integral = Clamp(integral + a.kPitchI * err * k * dt, -0.8, 0.8);
	return Clamp(pd + integral, -1, 1);
}

void Autopilot::Reset(const FlightState& s)
{
	targets.master = false;
	wasActive_ = false;
	pitchTarget_ = s.pitchDeg;
	pitchI_ = 0;
	vsTarget_ = s.vsFpm;
}

void Autopilot::Engage(const FlightState& s, bool on)
{
	targets.master = on;
	if (!on) return;
	targets.heading = targets.altitude = targets.speed = true;
	targets.headingDeg = std::round(s.headingDeg);
	targets.altitudeM = s.altM;
	targets.speedKt = std::round(s.iasKt);
	wasActive_ = false;
}

Controls Autopilot::Update(const FlightState& s, const Controls& pilot, const AircraftSpec& a, double dt)
{
	Controls c = pilot;
	if (!targets.master || !a.hasAutopilot || s.onGround)
	{
		wasActive_ = false;
		return c;
	}
	if (!wasActive_)
	{
		wasActive_ = true;
		pitchTarget_ = s.pitchDeg;
		pitchI_ = pilot.elevator;
		throttle_ = pilot.throttle;
		vsTarget_ = s.vsFpm;
	}
	if (targets.heading)
	{
		const double bank = Clamp(AngleDiff(targets.headingDeg, s.headingDeg) * 1.2, -25, 25);
		c.aileron = BankToAileron(s, a, bank);
		c.rudder = Clamp(0.03 * s.betaDeg, -0.3, 0.3); // Schiebewinkel ausgleichen
	}
	if (targets.altitude)
	{
		const double errFt = (targets.altitudeM - s.altM) * kMToFt;
		double want = Clamp(errFt * 5.0, -a.maxDescentFpm, a.maxClimbFpm);
		// Fahrt geht vor Hoehe: bei zu wenig Fahrt nicht weiter steigen
		const double margin = s.iasKt - a.vs1 * 1.25;
		if (want > 0) want *= Clamp(margin / 10.0, 0, 1);
		vsTarget_ = Approach(vsTarget_, want, 500 * dt * (a.power == PowerKind::Jet ? 3 : 1));
		const double tas = std::fmax(s.tasKt * 101.27, 1000);
		const double vsErr = Clamp((vsTarget_ - s.vsFpm) / tas * kRadToDeg, -6, 6);
		pitchTarget_ = Clamp(pitchTarget_ + vsErr * 0.55 * dt, -15, 18);
		c.elevator = PitchToElevator(s, a, pitchTarget_ + vsErr * 0.35, pitchI_, dt);
	}
	if (targets.speed && a.power != PowerKind::None)
	{
		const double err = targets.speedKt - s.iasKt;
		const double unit = a.vCruise / 100.0;
		throttle_ = Clamp(throttle_ + err / unit * 0.02 * dt, 0, 1);
		c.throttle = Clamp(throttle_ + err / unit * 0.04, 0, 1);
	}
	return c;
}

void BeginnerAssist::Reset(const FlightState& s)
{
	pitchTarget_ = s.pitchDeg;
	pitchI_ = 0;
	bankTarget_ = 0;
}

Controls BeginnerAssist::Update(const FlightState& s, const Controls& p, const AircraftSpec& a, double dt)
{
	Controls c = p;
	if (s.onGround)
	{
		// Am Boden direkte Steuerung, aber sanfteres Bugrad bei hoher Rollgeschwindigkeit
		c.rudder = p.rudder * Clamp(1.0 - s.gsKt / 140.0, 0.25, 1.0) - (std::fabs(p.rudder) < 0.05 ? s.rDeg * 0.03 : 0);
		c.aileron = Clamp(p.aileron - s.rollDeg * 0.02, -1, 1);
		// Beim Abheben weich begrenzen, damit das Heck nicht aufschlaegt
		c.elevator = Clamp(p.elevator - std::fmax(0.0, s.pitchDeg - 6.0) * 0.15 - s.qDeg * 0.04, -1, 1);
		pitchTarget_ = s.pitchDeg;
		bankTarget_ = 0;
		pitchI_ = c.elevator * 0.5;
		return c;
	}
	const double maxBank = a.power == PowerKind::None ? 45 : 40;
	bankTarget_ = Approach(bankTarget_, p.aileron * maxBank, 60 * dt);
	c.aileron = BankToAileron(s, a, bankTarget_);

	const double rate = a.power == PowerKind::Jet ? 10 : 8;
	pitchTarget_ = Clamp(pitchTarget_ + p.elevator * rate * dt, -20, 20);
	// Abrissschutz: nahe der Mindestfahrt die erlaubte Nasenlage absenken
	const double vmin = Lerp(a.vs1, a.vs0, s.flapsPos) * 1.15;
	double ceiling = Clamp((s.iasKt - vmin) * 1.2, -8, 20);
	// Beim Abfangen dicht ueber dem Boden soll die Fahrt abnehmen - dort die Nase nicht herunterdruecken
	ceiling = std::fmax(ceiling, Lerp(7.0, -8.0, SmoothStep(4, 15, s.aglM)));
	double cmd = std::fmin(pitchTarget_, std::fmin(ceiling, s.pitchDeg - s.alphaDeg + 11.0));
	if (p.elevator >= 0 && pitchTarget_ > ceiling) pitchTarget_ = ceiling;
	// Ueberfahrtschutz
	if (s.iasKt > a.vne * 0.93) cmd = std::fmax(cmd, 3.0);
	c.elevator = PitchToElevator(s, a, cmd, pitchI_, dt);
	c.rudder = Clamp(p.rudder * 0.6 + s.betaDeg * 0.03, -1, 1);
	return c;
}
} // namespace hw
