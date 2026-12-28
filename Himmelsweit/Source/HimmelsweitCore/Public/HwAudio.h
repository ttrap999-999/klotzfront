#pragma once
#include "HwAircraft.h"
#include <cstdint>
#include <vector>

namespace hw
{
struct AudioInput
{
	PowerKind power = PowerKind::Piston;
	double rpm = 0, n1 = 0, throttle = 0;
	bool engineRunning = false;
	double iasKt = 0, vneKt = 160;
	bool stallWarning = false, gearWarning = false;
	double groundRoll = 0;    // 0..1 Rollgeraeusch
	double rain = 0;          // 0..1
	bool cockpit = true;      // gedaempft
	double volume = 1;
};

/** Erzeugt alle Fluggeraeusche rechnerisch - keine Aufnahmen, keine fremden Rechte. */
class HIMMELSWEITCORE_API FlightSynth
{
public:
	explicit FlightSynth(int sampleRate = 48000);
	void SetInput(const AudioInput& i) { in_ = i; }
	/** Mono, -1..1. */
	void Render(float* out, int count);

private:
	double Noise();
	AudioInput in_, cur_;
	double rate_, phase_ = 0, prop_ = 0, whine_ = 0, horn_ = 0, beep_ = 0;
	double lpWind_ = 0, lpWind2_ = 0, lpJet_ = 0, lpRoll_ = 0, lpOut_ = 0, engine_ = 0;
	uint32_t seed_ = 22222;
};

enum class UiSound { Click, Hover, Success, Fail, Switch, Touchdown, Thunder, GearMove };
/** Kurze Einzeltoene, 48 kHz mono. */
HIMMELSWEITCORE_API std::vector<float> RenderUiSound(UiSound s, int sampleRate = 48000);
} // namespace hw
