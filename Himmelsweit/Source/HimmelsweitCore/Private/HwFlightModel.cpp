#include "HwFlightModel.h"

#include "FGFDMExec.h"
#include "initialization/FGInitialCondition.h"
#include "models/FGFCS.h"
#include "models/FGPropagate.h"

#include <cmath>
#include <sstream>

namespace hw
{
struct FlightModel::Impl
{
	std::unique_ptr<JSBSim::FGFDMExec> exec;
	double Get(const char* p) const { return exec->GetPropertyValue(p); }
	void Set(const char* p, double v) const { exec->SetPropertyValue(p, v); }
};

FlightModel::FlightModel() : impl_(new Impl) {}
FlightModel::~FlightModel() = default;

bool FlightModel::Load(const std::string& root, const AircraftSpec& spec, std::string* error)
{
	ready_ = false;
	spec_ = spec;
	JSBSim::FGJSBBase base;
	base.debug_lvl = 0;
	try
	{
		impl_->exec = std::make_unique<JSBSim::FGFDMExec>();
		auto& e = *impl_->exec;
		e.SetDebugLevel(0);
		e.SetRootDir(SGPath::fromUtf8(root));
		e.SetAircraftPath(SGPath("aircraft"));
		e.SetEnginePath(SGPath("engine"));
		e.SetSystemsPath(SGPath("systems"));
		if (!e.LoadModel(spec.id))
		{
			if (error) *error = "Flugzeugmodell konnte nicht geladen werden: " + spec.id;
			return false;
		}
		e.Setdt(kStep);
	}
	catch (const std::exception& ex)
	{
		if (error) *error = ex.what();
		return false;
	}
	ready_ = true;
	return true;
}

void FlightModel::SetFuelFraction(double f)
{
	if (!ready_ || spec_.power == PowerKind::None) return;
	const double cap = impl_->Get("hw/tank-capacity-lbs");
	impl_->Set("propulsion/tank[0]/contents-lbs", cap * Clamp(f, 0, 1));
}

bool FlightModel::Reset(const StartConditions& s)
{
	if (!ready_) return false;
	auto& e = *impl_->exec;
	touchdown_ = Touchdown();
	crashReason_.clear();
	accumulator_ = 0;
	sinkFpm_ = 0;
	terrainM_ = s.terrainM;
	payloadKg_ = s.payloadKg;
	cgHeightM_ = impl_->Get("hw/cg-height-m");
	try
	{
		// Bit 1: RunIC() nicht automatisch, wir setzen vorher eigene Startwerte.
		e.ResetToInitialConditions(2);
		e.Setdt(kStep);
		const bool ground = s.altAglM <= 0.01;
		impl_->Set("ic/lat-geod-deg", s.pos.lat);
		impl_->Set("ic/long-gc-deg", s.pos.lon);
		impl_->Set("ic/terrain-elevation-ft", s.terrainM * kMToFt);
		const double h = cgHeightM_ + (ground ? 0.0 : s.altAglM);
		impl_->Set("ic/h-agl-ft", h * kMToFt);
		impl_->Set("ic/phi-deg", 0);
		impl_->Set("ic/theta-deg", ground ? impl_->Get("hw/ground-pitch-deg") : 2.0);
		impl_->Set("ic/psi-true-deg", s.headingDeg);
		impl_->Set("ic/vc-kts", ground ? 0.0 : s.iasKt);
		impl_->Set("inertia/pointmass-weight-lbs[1]", s.payloadKg / kLbToKg);
		SetFuelFraction(s.fuelFraction);
		impl_->Set("gear/gear-cmd-norm", controls_.gearDown ? 1 : 0);
		impl_->Set("gear/gear-pos-norm", controls_.gearDown ? 1 : 0);
		// Gashebel vor dem Triebwerksstart setzen, sonst laeuft das Triebwerk mit Volllast an
		if (spec_.power != PowerKind::None)
		{
			impl_->Set("fcs/throttle-cmd-norm", controls_.throttle);
			impl_->Set("fcs/throttle-pos-norm", controls_.throttle);
			impl_->Set("fcs/mixture-cmd-norm", 1);
			impl_->Set("fcs/mixture-pos-norm", 1);
		}
		if (!e.RunIC()) return false;
		if (spec_.power != PowerKind::None)
		{
			controls_.ignition = controls_.fuelValve = s.engineRunning;
			if (s.engineRunning) impl_->Set("propulsion/set-running", -1);
			if (ground && s.engineRunning)
			{
				// JSBSim startet eingeschwungen bei Volllast: festhalten, bis der Leerlauf erreicht ist
				impl_->Set("forces/hold-down", 1);
				for (int k = 0; k < 720; ++k) e.Run();
				impl_->Set("forces/hold-down", 0);
			}
		}
	}
	catch (const std::exception&)
	{
		return false;
	}
	cur_ = FlightState();
	Read(cur_);
	airborneS_ = cur_.onGround ? 0 : 10;
	prev_ = shown_ = cur_;
	return true;
}

void FlightModel::Crash(const char* reason)
{
	if (cur_.crashed) return;
	cur_.crashed = true;
	crashReason_ = reason;
}

void FlightModel::Read(FlightState& s) const
{
	const auto& i = *impl_;
	s.timeS = i.exec->GetSimTime();
	s.pos.lat = i.Get("position/lat-geod-deg");
	s.pos.lon = i.Get("position/long-gc-deg");
	const double agl = i.Get("position/h-agl-ft") * kFtToM;
	s.altM = terrainM_ + agl;
	s.aglM = agl - cgHeightM_;
	s.rollDeg = i.Get("attitude/phi-deg");
	s.pitchDeg = i.Get("attitude/theta-deg");
	s.headingDeg = Wrap360(i.Get("attitude/psi-deg"));
	s.iasKt = std::fmax(0.0, i.Get("velocities/vc-kts"));
	s.tasKt = i.Get("velocities/vtrue-kts");
	s.gsKt = i.Get("velocities/vg-fps") * kFtToM * kMsToKt;
	s.vsFpm = i.Get("velocities/h-dot-fps") * 60.0;
	s.mach = i.Get("velocities/mach");
	const bool slow = s.tasKt < 5;
	s.alphaDeg = slow ? 0 : i.Get("aero/alpha-deg");
	s.betaDeg = slow ? 0 : i.Get("aero/beta-deg");
	s.nz = i.Get("accelerations/Nz");
	s.pDeg = i.Get("velocities/p-rad_sec") * kRadToDeg;
	s.qDeg = i.Get("velocities/q-rad_sec") * kRadToDeg;
	s.rDeg = i.Get("velocities/r-rad_sec") * kRadToDeg;
	s.velNorthMs = i.Get("velocities/v-north-fps") * kFtToM;
	s.velEastMs = i.Get("velocities/v-east-fps") * kFtToM;
	s.massKg = i.Get("inertia/weight-lbs") * kLbToKg;
	if (spec_.power != PowerKind::None)
	{
		s.thrustN = i.Get("propulsion/engine/thrust-lbs") * 4.4482216;
		s.engineRunning = i.Get("propulsion/engine/set-running") > 0.5;
		s.rpm = spec_.power == PowerKind::Piston ? i.Get("propulsion/engine/engine-rpm") : 0;
		s.n1 = spec_.power == PowerKind::Jet ? i.Get("propulsion/engine/n1") : 0;
		s.fuelKg = i.Get("propulsion/tank[0]/contents-lbs") * kLbToKg;
		s.fuelFraction = i.Get("propulsion/tank[0]/contents-lbs") / std::fmax(1.0, i.Get("hw/tank-capacity-lbs"));
	}
	s.flapsPos = i.Get("fcs/flap-pos-norm");
	s.gearPos = i.Get("gear/gear-pos-norm");
	s.spoilerPos = i.Get("fcs/speedbrake-pos-norm");
	s.aileronPos = i.Get("fcs/left-aileron-pos-rad") * kRadToDeg;
	s.elevatorPos = i.Get("fcs/elevator-pos-rad") * kRadToDeg;
	s.rudderPos = i.Get("fcs/rudder-pos-rad") * kRadToDeg;
	s.onGround = i.Get("gear/unit[0]/WOW") > 0.5 || i.Get("gear/unit[1]/WOW") > 0.5 || i.Get("gear/unit[2]/WOW") > 0.5;
	s.stalled = !s.onGround && s.tasKt > 15 && s.alphaDeg > i.Get("hw/stall-alpha-deg");
}

void FlightModel::StepOnce()
{
	auto& i = *impl_;
	const Controls c = controlFilter ? controlFilter(cur_, controls_, kStep) : controls_;

	i.Set("fcs/aileron-cmd-norm", Clamp(c.aileron, -1, 1));
	i.Set("fcs/elevator-cmd-norm", -Clamp(c.elevator, -1, 1)); // JSBSim: + = Ruder nach unten
	i.Set("fcs/pitch-trim-cmd-norm", -Clamp(c.elevatorTrim, -1, 1));
	i.Set("fcs/rudder-cmd-norm", -Clamp(c.rudder, -1, 1));
	i.Set("fcs/steer-cmd-norm", Clamp(c.rudder, -1, 1));
	i.Set("fcs/flap-cmd-norm", Clamp(c.flaps, 0, 1));
	i.Set("fcs/speedbrake-cmd-norm", Clamp(c.spoiler, 0, 1));
	i.Set("fcs/left-brake-cmd-norm", Clamp(c.brakeLeft, 0, 1));
	i.Set("fcs/right-brake-cmd-norm", Clamp(c.brakeRight, 0, 1));
	i.Set("fcs/center-brake-cmd-norm", Clamp((c.brakeLeft + c.brakeRight) / 2, 0, 1));
	i.Set("gear/gear-cmd-norm", c.gearDown || !spec_.retractableGear ? 1 : 0);
	if (spec_.power != PowerKind::None)
	{
		i.Set("fcs/throttle-cmd-norm", Clamp(c.throttle, 0, 1));
		i.Set("fcs/mixture-cmd-norm", c.fuelValve ? Clamp(c.mixture, 0, 1) : 0);
		if (spec_.power == PowerKind::Piston)
		{
			i.Set("propulsion/magneto_cmd", c.ignition ? 3 : 0);
			i.Set("propulsion/starter_cmd", c.starter ? 1 : 0);
		}
		else
		{
			i.Set("propulsion/cutoff_cmd", c.ignition && c.fuelValve ? 0 : 1);
			i.Set("propulsion/starter_cmd", c.starter ? 1 : 0);
		}
	}

	// Wind: JSBSim erwartet die Richtung, in die die Luft stroemt.
	const double to = (atmo_.windFromDeg + 180.0) * kDegToRad, w = atmo_.windKt * kKtToMs * kMToFt;
	i.Set("atmosphere/wind-north-fps", std::cos(to) * w);
	i.Set("atmosphere/wind-east-fps", std::sin(to) * w);
	i.Set("atmosphere/wind-down-fps", -atmo_.verticalMs * kMToFt);
	const bool turb = atmo_.turbulence > 0.01 && !cur_.onGround;
	i.Set("atmosphere/turb-type", turb ? 3 : 0); // MIL-F-8785C
	if (turb)
	{
		i.Set("atmosphere/turbulence/milspec/windspeed_at_20ft_AGL-fps", 10 + 60 * atmo_.turbulence);
		i.Set("atmosphere/turbulence/milspec/severity", 1 + std::floor(atmo_.turbulence * 5));
	}
	const double isa = 15.0 - 0.0065 * atmo_.fieldElevationM;
	i.Set("atmosphere/delta-T", (atmo_.temperatureC - isa) * 1.8);
	i.Set("atmosphere/P-sl-psf", atmo_.pressureHpa * 2.08854342);
	i.Set("position/terrain-elevation-asl-ft", terrainM_ * kMToFt);

	const bool wasAir = !cur_.onGround;
	const bool crashed = cur_.crashed;
	i.exec->Run();
	prev_ = cur_;
	Read(cur_);
	cur_.crashed = crashed;

	if (!std::isfinite(cur_.altM) || !std::isfinite(cur_.rollDeg) || !std::isfinite(cur_.iasKt))
	{
		cur_ = prev_;
		Crash("Das Flugzeug wurde überlastet.");
		return;
	}
	if (cur_.onGround)
	{
		if (wasAir && airborneS_ > 1.0)
		{
			touchdown_ = Touchdown();
			touchdown_.valid = true;
			touchdown_.vsFpm = sinkFpm_;
			touchdown_.iasKt = cur_.iasKt;
			touchdown_.rollDeg = cur_.rollDeg;
			touchdown_.pitchDeg = cur_.pitchDeg;
			touchdown_.headingDeg = cur_.headingDeg;
			touchdown_.pos = cur_.pos;
			touchdown_.timeS = cur_.timeS;
			if (-sinkFpm_ > spec_.maxTouchdownFpm) Crash("Zu hart aufgesetzt.");
		}
		airborneS_ = 0;
	}
	else
	{
		airborneS_ += kStep;
		sinkFpm_ = cur_.vsFpm;
	}
	if (touchdown_.valid && cur_.timeS - touchdown_.timeS < 1.0) touchdown_.peakG = std::fmax(touchdown_.peakG, cur_.nz);
	if (!cur_.onGround && airborneS_ > 1.0 && std::fabs(cur_.nz) > spec_.maxG * 1.5) Crash("Strukturbruch durch zu hohe Belastung.");
	if (cur_.iasKt > spec_.vne * 1.15) Crash("Strukturbruch durch zu hohe Geschwindigkeit.");
	if (cur_.gsKt > 8 || std::fabs(cur_.vsFpm) > 300)
	{
		if (i.Get("hw/structure-contact") > 0.5) Crash("Bodenberührung mit Rumpf oder Tragfläche.");
	}
}

bool FlightModel::Advance(double dt)
{
	if (!ready_) return false;
	if (cur_.crashed) return false;
	// Lange Haenger (Laden, Fenster verschoben) nicht nachholen
	accumulator_ += Clamp(dt, 0.0, 0.25);
	try
	{
		while (accumulator_ >= kStep && !cur_.crashed)
		{
			StepOnce();
			accumulator_ -= kStep;
		}
	}
	catch (const std::exception&)
	{
		Crash("Das Flugzeug wurde überlastet.");
	}
	const double t = Clamp(accumulator_ / kStep, 0, 1);
	shown_ = cur_;
	shown_.pos.lat = Lerp(prev_.pos.lat, cur_.pos.lat, t);
	shown_.pos.lon = std::fabs(cur_.pos.lon - prev_.pos.lon) > 180 ? cur_.pos.lon : Lerp(prev_.pos.lon, cur_.pos.lon, t);
	shown_.altM = Lerp(prev_.altM, cur_.altM, t);
	shown_.rollDeg = prev_.rollDeg + AngleDiff(cur_.rollDeg, prev_.rollDeg) * t;
	shown_.pitchDeg = Lerp(prev_.pitchDeg, cur_.pitchDeg, t);
	shown_.headingDeg = Wrap360(prev_.headingDeg + AngleDiff(cur_.headingDeg, prev_.headingDeg) * t);
	return !cur_.crashed;
}
} // namespace hw
