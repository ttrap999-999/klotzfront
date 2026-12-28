#include "HwAudio.h"
#include <cmath>

namespace hw
{
namespace
{
constexpr double kTau = 2 * kPi;
double Wrap1(double p) { return p - std::floor(p); }
/** Weiche Begrenzung ohne hartes Abschneiden. */
double Soft(double v) { return std::tanh(v); }
} // namespace

FlightSynth::FlightSynth(int sr) : rate_(sr) {}

double FlightSynth::Noise()
{
	seed_ ^= seed_ << 13; seed_ ^= seed_ >> 17; seed_ ^= seed_ << 5;
	return static_cast<double>(seed_) / 2147483648.0 - 1.0;
}

void FlightSynth::Render(float* out, int n)
{
	const double k = 1.0 - std::exp(-1.0 / (rate_ * 0.06)); // Parameter ueber 60 ms glaetten: kein Knacken
	for (int i = 0; i < n; ++i)
	{
		cur_.rpm += (in_.rpm - cur_.rpm) * k;
		cur_.n1 += (in_.n1 - cur_.n1) * k;
		cur_.throttle += (in_.throttle - cur_.throttle) * k;
		cur_.iasKt += (in_.iasKt - cur_.iasKt) * k;
		cur_.groundRoll += (in_.groundRoll - cur_.groundRoll) * k;
		cur_.rain += (in_.rain - cur_.rain) * k;
		cur_.volume += (in_.volume - cur_.volume) * k;
		engine_ += ((in_.engineRunning ? 1.0 : 0.0) - engine_) * k * 0.15;
		double v = 0;

		if (in_.power == PowerKind::Piston && cur_.rpm > 20)
		{
			// Vierzylinder-Viertakt: zwei Zuendungen je Umdrehung, dazu Propeller-Blattfrequenz
			const double rps = cur_.rpm / 60.0;
			phase_ = Wrap1(phase_ + rps * 0.5 / rate_);
			prop_ = Wrap1(prop_ + rps * 2 / rate_);
			const double cyl = Wrap1(phase_ * 4);
			const int which = static_cast<int>(phase_ * 4) & 3;
			static const double uneven[4] = {1.0, 0.86, 0.95, 0.8};
			const double pulse = std::exp(-cyl * 7.0) * std::sin(kTau * cyl * 2.6) * uneven[which];
			const double load = 0.35 + 0.65 * cur_.throttle;
			v += engine_ * load * (0.75 * pulse + 0.18 * std::sin(kTau * phase_ * 2) + 0.05 * Noise() * std::exp(-cyl * 5));
			v += 0.28 * load * std::sin(kTau * prop_ + 0.6 * std::sin(kTau * prop_)) * Clamp(cur_.rpm / 2400, 0, 1);
		}
		else if (in_.power == PowerKind::Jet && cur_.n1 > 1)
		{
			const double s = cur_.n1 / 100;
			whine_ = Wrap1(whine_ + (700 + 2600 * s) / rate_);
			lpJet_ += (Noise() - lpJet_) * (0.02 + 0.10 * s);
			v += 0.9 * s * s * lpJet_ * 2.2 + 0.06 * s * (std::sin(kTau * whine_) + 0.4 * std::sin(kTau * whine_ * 2));
		}

		// Fahrtwind
		const double wind = Clamp(cur_.iasKt / in_.vneKt, 0, 1.3);
		lpWind_ += (Noise() - lpWind_) * (0.015 + 0.10 * wind);
		lpWind2_ += (lpWind_ - lpWind2_) * 0.4;
		v += lpWind2_ * wind * wind * 1.9;

		if (cur_.groundRoll > 0.001)
		{
			lpRoll_ += (Noise() - lpRoll_) * 0.012;
			v += lpRoll_ * cur_.groundRoll * 2.4;
		}
		if (cur_.rain > 0.01) v += Noise() * 0.045 * cur_.rain;

		const double cut = in_.cockpit ? 0.22 : 0.6;
		lpOut_ += (v - lpOut_) * cut;
		double o = lpOut_ * (in_.cockpit ? 0.8 : 1.0);

		// Warntoene liegen im Cockpit ungedaempft darueber
		if (in_.stallWarning)
		{
			horn_ = Wrap1(horn_ + 412.0 / rate_);
			o += 0.16 * (std::sin(kTau * horn_) + 0.5 * std::sin(kTau * horn_ * 2) + 0.3 * std::sin(kTau * horn_ * 3));
		}
		if (in_.gearWarning)
		{
			beep_ = Wrap1(beep_ + 2.2 / rate_);
			if (beep_ < 0.5) o += 0.14 * std::sin(kTau * beep_ * 740 / 2.2);
		}
		out[i] = static_cast<float>(Soft(o * 0.8) * Clamp(cur_.volume, 0, 1));
	}
}

std::vector<float> RenderUiSound(UiSound s, int sr)
{
	double len = 0.08;
	switch (s)
	{
	case UiSound::Hover: len = 0.04; break;
	case UiSound::Success: len = 0.9; break;
	case UiSound::Fail: len = 0.8; break;
	case UiSound::Touchdown: len = 0.45; break;
	case UiSound::Thunder: len = 4.5; break;
	case UiSound::GearMove: len = 1.6; break;
	default: break;
	}
	std::vector<float> o(static_cast<size_t>(len * sr));
	uint32_t seed = 4711;
	double lp = 0, lp2 = 0;
	for (size_t i = 0; i < o.size(); ++i)
	{
		const double t = static_cast<double>(i) / sr;
		seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5;
		const double nz = static_cast<double>(seed) / 2147483648.0 - 1.0;
		const auto tone = [&](double f, double t0, double decay) { return t < t0 ? 0.0 : std::sin(kTau * f * (t - t0)) * std::exp(-(t - t0) * decay); };
		double v = 0;
		switch (s)
		{
		case UiSound::Click: v = 0.35 * tone(660, 0, 55) + 0.15 * tone(1320, 0, 80); break;
		case UiSound::Hover: v = 0.12 * tone(880, 0, 110); break;
		case UiSound::Switch: v = (0.5 * nz + 0.4 * tone(190, 0, 60)) * std::exp(-t * 130) + 0.25 * nz * (t > 0.03 ? std::exp(-(t - 0.03) * 220) : 0); break;
		case UiSound::Success: v = 0.25 * (tone(523.25, 0, 5) + tone(659.25, 0.12, 5) + tone(783.99, 0.24, 4) + tone(1046.5, 0.36, 5)); break;
		case UiSound::Fail: v = 0.3 * (tone(330, 0, 6) + tone(262, 0.18, 5) + tone(196, 0.36, 5)); break;
		case UiSound::Touchdown: lp += (nz - lp) * 0.25; v = (lp * 1.1 + 0.4 * tone(70, 0, 14)) * std::exp(-t * 9); break;
		case UiSound::Thunder:
			lp += (nz - lp) * 0.02; lp2 += (lp - lp2) * 0.05;
			v = (lp2 * 9 * (0.6 + 0.4 * std::sin(t * 9) * std::sin(t * 3.7)) + (t < 0.25 ? nz * 0.25 * std::exp(-t * 14) : 0)) * std::exp(-t * 0.9); break;
		case UiSound::GearMove: lp += (nz - lp) * 0.1; v = (0.12 * std::sin(kTau * 118 * t) + 0.08 * std::sin(kTau * 236 * t) + 0.2 * lp) * std::sin(kPi * t / len); break;
		}
		const double edge = std::fmin(1.0, std::fmin(t * 400, (len - t) * 200)); // Ein-/Ausblenden gegen Knacken
		o[i] = static_cast<float>(Soft(v) * Clamp(edge, 0, 1));
	}
	return o;
}
} // namespace hw
