#include "HimInstrumente.h"
#include "HimFlugzeug.h"
#include "HimZeichnen.h"

namespace
{
const FLinearColor kWeiss(0.85f, 0.86f, 0.86f), kGruen(0.05f, 0.75f, 0.2f), kGelb(0.95f, 0.65f, 0.02f), kRot(0.9f, 0.05f, 0.03f), kDunkel(0.006f, 0.007f, 0.009f), kGrau(0.25f, 0.27f, 0.29f), kCyan(0.1f, 0.75f, 0.9f);

void Gehaeuse(FHimStift& S, FVector2D M, double R)
{
	S.Hoch(); S.Scheibe(M, R + 9, FLinearColor(0.075f, 0.078f, 0.085f));
	S.Hoch(); S.Scheibe(M, R, kDunkel);
	S.Hoch();
}
void Zeiger(FHimStift& S, FVector2D M, double Winkel, double Laenge, double Breite, FLinearColor F)
{
	S.Flaeche({FHimStift::Kreis(M, Breite, Winkel - 90), FHimStift::Kreis(M, Laenge, Winkel), FHimStift::Kreis(M, Breite, Winkel + 90), FHimStift::Kreis(M, Breite * 2.5, Winkel + 180)}, F);
}
} // namespace

void SHimInstrumente::Construct(const FArguments& A)
{
	F = A._Flugzeug;
	SetCanTick(false);
}

int32 SHimInstrumente::OnPaint(const FPaintArgs&, const FGeometry& G, const FSlateRect&, FSlateWindowElementList& Out, int32 Ebene, const FWidgetStyle&, bool) const
{
	FHimStift S(G, Out, Ebene);
	const FVector2D Gr(G.GetLocalSize());
	S.Kasten(FVector2D::ZeroVector, Gr, FLinearColor(0.022f, 0.023f, 0.026f));
	if (!F.IsValid()) return Ebene;
	const double R = 132, X0 = 162, DX = 292, Y0 = 152, DY = 288;
	Fahrtmesser(S, {X0, Y0}, R);
	Horizont(S, {X0 + DX, Y0}, R);
	Hoehenmesser(S, {X0 + 2 * DX, Y0}, R);
	Wendezeiger(S, {X0, Y0 + DY}, R);
	Kurskreisel(S, {X0 + DX, Y0 + DY}, R);
	Variometer(S, {X0 + 2 * DX, Y0 + DY}, R);
	Triebwerk(S, {912, 20}, {604, 552});

	// Beschriftung der Schalterreihe; die Schalter selbst sind echte Koerper davor
	S.Hoch();
	S.Kasten({12, 588}, {Gr.X - 24, 122}, FLinearColor(0.012f, 0.012f, 0.014f));
	S.Hoch();
	const hw::AircraftSpec& D = F->Daten();
	for (int32 i = 0; i < static_cast<int32>(EHimSchalter::Schub); ++i)
	{
		const EHimSchalter A = static_cast<EHimSchalter>(i);
		if ((A == EHimSchalter::Fahrwerk && !D.retractableGear) || (A == EHimSchalter::Bremsklappen && !D.hasSpoiler) || (A == EHimSchalter::Klappen && !D.hasFlaps)
			|| (A >= EHimSchalter::Autopilot && !D.hasAutopilot) || (A <= EHimSchalter::Benzin && D.power == hw::PowerKind::None)) continue;
		const FVector2D P = AHimFlugzeug::SchalterOrt(A) * Gr;
		const bool bAn = F->Schalterstellung(A);
		S.Text(AHimFlugzeug::SchalterName(A), {P.X, 602}, 13, kWeiss);
		S.Scheibe({P.X, 696}, 6, bAn ? kGruen : FLinearColor(0.06f, 0.06f, 0.06f), 14);
	}
	return Ebene;
}

void SHimInstrumente::Fahrtmesser(FHimStift& S, FVector2D M, double R) const
{
	const hw::AircraftSpec& D = F->Daten();
	const hw::FlightState& Z = F->Zustand();
	Gehaeuse(S, M, R);
	const double Max = FMath::CeilToDouble(D.vne * 1.12 / 20.0) * 20.0;
	const auto W = [Max](double V) { return FMath::Clamp(V / Max, 0.0, 1.0) * 320.0 + 10.0; };
	S.Bogen(M, R - 12, W(D.vs0), W(D.vs0 + (D.vCruise - D.vs0) * 0.45), kWeiss, 5);
	S.Bogen(M, R - 5, W(D.vs1), W(D.vne * 0.8), kGruen, 6);
	S.Bogen(M, R - 5, W(D.vne * 0.8), W(D.vne), kGelb, 6);
	S.Linie(FHimStift::Kreis(M, R - 22, W(D.vne)), FHimStift::Kreis(M, R, W(D.vne)), kRot, 6);
	const double St = Max > 300 ? 50.0 : 20.0;
	for (double V = 0; V <= Max; V += St / 2)
	{
		const bool bGross = FMath::IsNearlyZero(FMath::Fmod(V + 1e-6, St), 1e-3);
		S.Linie(FHimStift::Kreis(M, R - (bGross ? 24 : 16), W(V)), FHimStift::Kreis(M, R - 3, W(V)), kWeiss, bGross ? 3 : 1.5f);
		if (bGross && V > 0) S.Text(FString::FromInt(FMath::RoundToInt32(V)), FHimStift::Kreis(M, R - 44, W(V)), 14, kWeiss);
	}
	S.Text(TEXT("FAHRT  kt"), M + FVector2D(0, -56), 11, kGrau);
	S.Text(FString::FromInt(FMath::RoundToInt32(Z.iasKt)), M + FVector2D(0, -32), 18, kCyan, 0.5, true);
	S.Hoch();
	Zeiger(S, M, W(Z.iasKt), R - 20, 5, kWeiss);
}

void SHimInstrumente::Horizont(FHimStift& S, FVector2D M, double R) const
{
	const hw::FlightState& Z = F->Zustand();
	S.Hoch(); S.Scheibe(M, R + 9, FLinearColor(0.075f, 0.078f, 0.085f));
	const FLinearColor Himmel(0.02f, 0.19f, 0.5f), Erde(0.19f, 0.09f, 0.025f);
	const double ProGrad = R / 26.0;
	const double Versatz = FMath::Clamp(Z.pitchDeg * ProGrad, -R * 0.86, R * 0.86); // + = Horizont unter der Mitte
	// Drehung des Horizonts: Rechtslage kippt ihn nach links
	const double W = FMath::DegreesToRadians(-Z.rollDeg);
	const FVector2D L(FMath::Cos(W), FMath::Sin(W)), U(FMath::Sin(W), -FMath::Cos(W)); // laengs des Horizonts, zum Himmel
	S.Hoch(); S.Scheibe(M, R, Himmel);
	{
		// Kreisabschnitt unterhalb der Horizontlinie
		const double Halb = FMath::Acos(FMath::Clamp(Versatz / R, -1.0, 1.0));
		TArray<FVector2D> P;
		for (int32 i = 0; i <= 32; ++i)
		{
			const double A = FMath::Lerp(-Halb, Halb, i / 32.0); // Winkel um die Richtung "Erde"
			P.Add(M - U * (R * FMath::Cos(A)) + L * (R * FMath::Sin(A)));
		}
		S.Hoch(); S.Flaeche(P, Erde);
	}
	S.Hoch();
	const FVector2D H = M - U * Versatz;
	const double HB = FMath::Sqrt(FMath::Max(0.0, R * R - Versatz * Versatz));
	S.Linie(H - L * HB, H + L * HB, kWeiss, 3);
	for (int32 g = -80; g <= 80; g += 5)
	{
		const double Y = g * ProGrad - Z.pitchDeg * ProGrad;
		if (g == 0 || FMath::Abs(Y) > R * 0.62) continue;
		const double B = g % 10 == 0 ? 34 : 17;
		const FVector2D P = M + U * Y;
		S.Linie(P - L * B, P + L * B, kWeiss, 2);
		if (g % 10 == 0) S.Text(FString::FromInt(FMath::Abs(g)), P + L * (B + 15), 11, kWeiss);
	}
	for (const int32 g : {-60, -45, -30, -20, -10, 0, 10, 20, 30, 45, 60})
		S.Linie(FHimStift::Kreis(M, R - (g % 30 == 0 ? 17 : 10), g - Z.rollDeg), FHimStift::Kreis(M, R - 1, g - Z.rollDeg), kWeiss, 2);
	S.Hoch();
	S.Flaeche({M + FVector2D(0, -R + 18), M + FVector2D(-9, -R + 34), M + FVector2D(9, -R + 34)}, kGelb);
	S.Linie(M + FVector2D(-72, 0), M + FVector2D(-26, 0), kGelb, 6);
	S.Linie(M + FVector2D(26, 0), M + FVector2D(72, 0), kGelb, 6);
	S.Scheibe(M, 5, kGelb, 12);
}

void SHimInstrumente::Hoehenmesser(FHimStift& S, FVector2D M, double R) const
{
	Gehaeuse(S, M, R);
	const double Ft = (F->Zustand().altM - F->GeoidM()) * hw::kMToFt;
	for (int32 i = 0; i < 50; ++i)
	{
		const bool b = i % 5 == 0;
		S.Linie(FHimStift::Kreis(M, R - (b ? 22 : 11), i * 7.2), FHimStift::Kreis(M, R - 3, i * 7.2), kWeiss, b ? 3 : 1.2f);
		if (b) S.Text(FString::FromInt(i / 5), FHimStift::Kreis(M, R - 40, i * 7.2), 18, kWeiss, 0.5, true);
	}
	S.Text(TEXT("HÖHE  ft"), M + FVector2D(0, -44), 11, kGrau);
	S.Kasten(M + FVector2D(-46, 32), {92, 32}, FLinearColor(0.03f, 0.03f, 0.035f));
	S.Hoch();
	S.Text(FString::FromInt(FMath::RoundToInt32(Ft / 10.0) * 10), M + FVector2D(0, 48), 17, kCyan, 0.5, true);
	Zeiger(S, M, FMath::Fmod(Ft, 100000.0) / 100000.0 * 360.0, R * 0.42, 4, kGrau);
	Zeiger(S, M, FMath::Fmod(Ft, 10000.0) / 10000.0 * 360.0, R * 0.56, 7, kWeiss);
	S.Hoch();
	Zeiger(S, M, FMath::Fmod(Ft, 1000.0) / 1000.0 * 360.0, R - 14, 5, kWeiss);
}

void SHimInstrumente::Wendezeiger(FHimStift& S, FVector2D M, double R) const
{
	const hw::FlightState& Z = F->Zustand();
	Gehaeuse(S, M, R);
	for (const double g : {-90.0, 90.0}) S.Linie(FHimStift::Kreis(M, R - 26, g), FHimStift::Kreis(M, R - 5, g), kWeiss, 4);
	S.Linie(FHimStift::Kreis(M, R - 26, 110), FHimStift::Kreis(M, R - 5, 110), kWeiss, 6);
	S.Linie(FHimStift::Kreis(M, R - 26, -110), FHimStift::Kreis(M, R - 5, -110), kWeiss, 6);
	S.Text(TEXT("L"), FHimStift::Kreis(M, R - 40, -114), 14, kWeiss);
	S.Text(TEXT("R"), FHimStift::Kreis(M, R - 40, 114), 14, kWeiss);
	S.Text(TEXT("KURVE"), M + FVector2D(0, -52), 11, kGrau);
	S.Text(TEXT("2 MIN"), M + FVector2D(0, 92), 11, kGrau);
	// Standardkurve (3 Grad/s) = 20 Grad Ausschlag
	const double A = FMath::DegreesToRadians(FMath::Clamp(Z.rDeg / 3.0 * 20.0, -38.0, 38.0));
	const FVector2D L(FMath::Cos(A), FMath::Sin(A)), Oben(FMath::Sin(A), -FMath::Cos(A));
	S.Hoch();
	S.Linie(M - L * (R - 34), M + L * (R - 34), kWeiss, 8);
	S.Linie(M, M + Oben * 26, kWeiss, 6);
	S.Scheibe(M, 11, kWeiss, 18);
	// Libelle: rollt zur Seite, in die das Flugzeug schiebt
	const double K = FMath::Clamp(Z.betaDeg / 8.0, -1.0, 1.0);
	S.Kasten(M + FVector2D(-62, 48), {124, 26}, FLinearColor(0.10f, 0.11f, 0.09f));
	S.Hoch();
	S.Scheibe(M + FVector2D(K * 46, 61), 11, FLinearColor(0.55f, 0.55f, 0.52f), 18);
	S.Linie(M + FVector2D(-14, 47), M + FVector2D(-14, 75), kGrau, 3);
	S.Linie(M + FVector2D(14, 47), M + FVector2D(14, 75), kGrau, 3);
}

void SHimInstrumente::Kurskreisel(FHimStift& S, FVector2D M, double R) const
{
	const double K = F->Zustand().headingDeg;
	Gehaeuse(S, M, R);
	static const TCHAR* Namen[] = {TEXT("N"), TEXT("3"), TEXT("6"), TEXT("O"), TEXT("12"), TEXT("15"), TEXT("S"), TEXT("21"), TEXT("24"), TEXT("W"), TEXT("30"), TEXT("33")};
	for (int32 g = 0; g < 360; g += 10)
	{
		const bool b = g % 30 == 0;
		S.Linie(FHimStift::Kreis(M, R - (b ? 20 : 12), g - K), FHimStift::Kreis(M, R - 3, g - K), kWeiss, b ? 3 : 1.5f);
		if (b) S.Text(Namen[g / 30], FHimStift::Kreis(M, R - 36, g - K), 16, g % 90 == 0 ? kGelb : kWeiss, 0.5, g % 90 == 0);
	}
	S.Hoch();
	const hw::AutopilotTargets& A = F->ApZiele();
	if (F->Daten().hasAutopilot) S.Flaeche({FHimStift::Kreis(M, R - 16, A.headingDeg - K), FHimStift::Kreis(M, R + 2, A.headingDeg - K - 6), FHimStift::Kreis(M, R + 2, A.headingDeg - K + 6)}, FLinearColor(0.95f, 0.3f, 0.05f));
	// Flugzeugsymbol
	S.Linie(M + FVector2D(0, -34), M + FVector2D(0, 30), kGelb, 5);
	S.Linie(M + FVector2D(-34, 0), M + FVector2D(34, 0), kGelb, 5);
	S.Linie(M + FVector2D(-13, 28), M + FVector2D(13, 28), kGelb, 4);
	S.Text(FString::Printf(TEXT("%03d°"), FMath::RoundToInt32(K) % 360), M + FVector2D(0, 58), 17, kCyan, 0.5, true);
}

void SHimInstrumente::Variometer(FHimStift& S, FVector2D M, double R) const
{
	Gehaeuse(S, M, R);
	const bool bJet = F->Daten().power == hw::PowerKind::Jet;
	const double Max = bJet ? 6000 : 2000; // ft/min
	const auto W = [Max](double V) { return -90.0 + FMath::Clamp(V / Max, -1.05, 1.05) * 170.0; };
	for (int32 i = -8; i <= 8; ++i)
	{
		const double V = Max * i / 8.0;
		const bool b = i % 2 == 0;
		S.Linie(FHimStift::Kreis(M, R - (b ? 22 : 13), W(V)), FHimStift::Kreis(M, R - 3, W(V)), kWeiss, b ? 3 : 1.5f);
		if (b && (i != -8)) S.Text(FString::SanitizeFloat(FMath::Abs(V) / 1000.0, 0), FHimStift::Kreis(M, R - 42, W(V)), 14, kWeiss);
	}
	S.Text(TEXT("STEIGEN"), M + FVector2D(22, -20), 11, kGrau);
	S.Text(TEXT("1000 ft/min"), M + FVector2D(22, 22), 11, kGrau);
	S.Hoch();
	Zeiger(S, M, W(F->Zustand().vsFpm), R - 18, 5, kWeiss);
}

void SHimInstrumente::Triebwerk(FHimStift& S, FVector2D O, FVector2D G) const
{
	const hw::AircraftSpec& D = F->Daten();
	const hw::FlightState& Z = F->Zustand();
	const hw::Controls& C = F->Steuerung();
	S.Hoch();
	S.Kasten(O, G, FLinearColor(0.004f, 0.006f, 0.009f));
	S.Hoch();
	double Y = O.Y + 32;
	const double X = O.X + 26, Bal = O.X + 230, BB = 240;
	const auto Balken = [&](const TCHAR* Name, double Anteil, const FString& Wert, FLinearColor Farbe)
	{
		S.Text(Name, {X, Y}, 17, kWeiss, 0);
		S.Kasten({Bal, Y - 9}, {BB, 18}, FLinearColor(0.05f, 0.055f, 0.06f));
		S.Hoch();
		S.Kasten({Bal, Y - 9}, {BB * FMath::Clamp(Anteil, 0.0, 1.0), 18}, Farbe);
		S.Text(Wert, {O.X + G.X - 20, Y}, 17, kCyan, 1, true);
		Y += 41;
	};
	if (D.power == hw::PowerKind::Piston) Balken(TEXT("Drehzahl"), Z.rpm / 2700.0, FString::Printf(TEXT("%d"), FMath::RoundToInt32(Z.rpm / 10) * 10), Z.rpm > 2720 ? kRot : kGruen);
	if (D.power == hw::PowerKind::Jet) Balken(TEXT("Triebwerk N1"), Z.n1 / 100.0, FString::Printf(TEXT("%.0f %%"), Z.n1), Z.n1 > 101 ? kRot : kGruen);
	if (D.power != hw::PowerKind::None)
	{
		Balken(TEXT("Schub"), C.throttle, FString::Printf(TEXT("%.0f %%"), C.throttle * 100), kWeiss);
		Balken(TEXT("Treibstoff"), Z.fuelFraction, FString::Printf(TEXT("%.0f kg"), Z.fuelKg), Z.fuelFraction < 0.12 ? kRot : Z.fuelFraction < 0.25 ? kGelb : kGruen);
	}
	Balken(TEXT("Last"), Z.nz / D.maxG, FString::Printf(TEXT("%.1f g"), Z.nz), Z.nz > D.maxG * 0.85 ? kRot : kGruen);
	Balken(TEXT("Trimmung"), 0.5 + C.elevatorTrim / 2, FString::Printf(TEXT("%+.0f %%"), C.elevatorTrim * 100), kWeiss);
	if (D.hasFlaps) Balken(TEXT("Klappen"), Z.flapsPos, FString::Printf(TEXT("%.0f %%"), Z.flapsPos * 100), kWeiss);
	if (D.hasSpoiler) Balken(TEXT("Bremsklappen"), Z.spoilerPos, FString::Printf(TEXT("%.0f %%"), Z.spoilerPos * 100), kGelb);
	if (D.retractableGear)
	{
		const bool bUnten = Z.gearPos > 0.98, bOben = Z.gearPos < 0.02;
		S.Text(TEXT("Fahrwerk"), {X, Y}, 17, kWeiss, 0);
		for (int32 i = 0; i < 3; ++i) S.Scheibe({Bal + 20 + i * 34.0, Y}, 11, bUnten ? kGruen : bOben ? FLinearColor(0.05f, 0.05f, 0.05f) : kRot, 18);
		S.Text(bUnten ? TEXT("AUSGEFAHREN") : bOben ? TEXT("EINGEFAHREN") : TEXT("FÄHRT"), {O.X + G.X - 20, Y}, 15, kCyan, 1, true);
		Y += 41;
	}
	const double Vs = FMath::Lerp(D.vs1, D.vs0, Z.flapsPos);
	if (!Z.onGround && Z.iasKt < Vs * 1.06) S.Text(TEXT("ÜBERZIEHWARNUNG"), {O.X + G.X / 2, Y + 4}, 22, kRot, 0.5, true);

	if (!D.hasAutopilot) return;
	const hw::AutopilotTargets& A = F->ApZiele();
	const double AY = O.Y + G.Y - 116;
	S.Kasten({O.X + 14, AY}, {G.X - 28, 102}, FLinearColor(0.02f, 0.028f, 0.034f));
	S.Hoch();
	S.Text(A.master ? TEXT("AUTOPILOT EIN") : TEXT("AUTOPILOT AUS"), {O.X + 30, AY + 22}, 15, A.master ? kGruen : kGrau, 0, true);
	const auto Feld = [&](double FX, const TCHAR* Name, const FString& W, bool bAn)
	{
		const FLinearColor Fa = A.master && bAn ? kGruen : kGrau;
		S.Text(Name, {FX, AY + 46}, 13, Fa);
		S.Text(W, {FX, AY + 76}, 23, A.master && bAn ? kGruen : kWeiss, 0.5, true);
	};
	Feld(O.X + 110, TEXT("HÖHE ft"), FString::FromInt(FMath::RoundToInt32((A.altitudeM - F->GeoidM()) * hw::kMToFt / 10.0) * 10), A.altitude);
	Feld(O.X + 300, TEXT("KURS"), FString::Printf(TEXT("%03d°"), FMath::RoundToInt32(A.headingDeg) % 360), A.heading);
	Feld(O.X + 490, TEXT("FAHRT kt"), FString::FromInt(FMath::RoundToInt32(A.speedKt)), A.speed);
}
