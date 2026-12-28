#include "HimAnzeige.h"
#include "HimFlugzeug.h"
#include "HimSpielinstanz.h"
#include "HimSpielmodus.h"
#include "HimWelt.h"
#include "HimWetter.h"
#include "HimZeichnen.h"

namespace
{
const FLinearColor kHell(0.93f, 0.95f, 0.96f), kMatt(0.62f, 0.7f, 0.75f), kFeld(0.008f, 0.018f, 0.028f, 0.72f), kAkzent(1.f, 0.62f, 0.12f), kGut(0.2f, 0.85f, 0.4f), kSchlecht(1.f, 0.16f, 0.1f);
FString Zeit(double S) { const int32 T = FMath::Max(0, FMath::CeilToInt32(S)); return FString::Printf(TEXT("%d:%02d"), T / 60, T % 60); }
} // namespace

void SHimAnzeige::Construct(const FArguments& A)
{
	Modus = A._Modus;
	SetVisibility(EVisibility::HitTestInvisible);
}

int32 SHimAnzeige::OnPaint(const FPaintArgs&, const FGeometry& G, const FSlateRect&, FSlateWindowElementList& Out, int32 Ebene, const FWidgetStyle&, bool) const
{
	if (!Modus.IsValid() || !Modus->Flugzeug() || !Modus->Himmel() || !Modus->Erde()) return Ebene;
	if (Modus->Phase() != EHimPhase::Flug && Modus->Phase() != EHimPhase::Pause) return Ebene;
	const AHimFlugzeug& F = *Modus->Flugzeug();
	const UHimSpielinstanz& Sp = *Modus->Spiel();
	const hw::FlightState& Z = F.Zustand();
	const hw::AircraftSpec& D = F.Daten();
	const FVector2D Gr(G.GetLocalSize());
	FHimStift S(G, Out, Ebene);

	// Warnungen immer zeigen, auch bei ausgeblendeter Anzeige
	const double Vs = FMath::Lerp(D.vs1, D.vs0, Z.flapsPos);
	FString Warnung;
	if (Z.crashed) Warnung = TEXT("ABSTURZ");
	else if (!Z.onGround && (Z.stalled || Z.iasKt < Vs * 1.06)) Warnung = TEXT("ZU LANGSAM - NASE RUNTER, GAS GEBEN");
	else if (Z.iasKt > D.vne) Warnung = TEXT("ZU SCHNELL");
	else if (D.retractableGear && Z.gearPos < 0.9 && Z.aglM < 200 && Z.vsFpm < -100) Warnung = TEXT("FAHRWERK AUSFAHREN");
	else if (F.Steuerung().throttle > 0.1 && F.Schalterstellung(EHimSchalter::Parkbremse) && Z.onGround) Warnung = TEXT("PARKBREMSE IST FEST");
	if (!Warnung.IsEmpty() && FMath::Fmod(FPlatformTime::Seconds(), 0.8) < 0.55)
	{
		const double B = FHimStift::Breite(Warnung, 22, true) + 44;
		S.Kasten({Gr.X / 2 - B / 2, Gr.Y * 0.24}, {B, 46}, FLinearColor(0.35f, 0.01f, 0.01f, 0.85f));
		S.Hoch();
		S.Text(Warnung, {Gr.X / 2, Gr.Y * 0.24 + 23}, 22, FLinearColor::White, 0.5, true);
	}
	if (!F.Hinweis().IsEmpty())
	{
		const double B = FHimStift::Breite(F.Hinweis(), 14) + 28;
		S.Kasten({Gr.X / 2 - B / 2, Gr.Y - 142}, {B, 32}, kFeld);
		S.Hoch();
		S.Text(F.Hinweis(), {Gr.X / 2, Gr.Y - 126}, 14, kHell);
	}
	if (!F.AnzeigeAn()) return Ebene;

	// ---- Werteleiste unten links ----
	struct FWert { FString Name, Wert, Klein; FLinearColor Farbe = kHell; };
	TArray<FWert> W;
	W.Add({TEXT("FAHRT"), FString::Printf(TEXT("%.0f kt"), Z.iasKt), FString::Printf(TEXT("%.0f km/h"), Z.iasKt * 1.852)});
	const double Msl = Z.altM - F.GeoidM();
	W.Add({TEXT("HÖHE"), FString::Printf(TEXT("%.0f ft"), Msl * hw::kMToFt), FString::Printf(TEXT("%.0f m"), Msl)});
	W.Add({TEXT("ÜBER GRUND"), FString::Printf(TEXT("%.0f m"), FMath::Max(0.0, Z.aglM)), FString::Printf(TEXT("%.0f ft"), FMath::Max(0.0, Z.aglM) * hw::kMToFt)});
	W.Add({TEXT("STEIGEN"), FString::Printf(TEXT("%+.0f ft/min"), Z.vsFpm), FString::Printf(TEXT("%+.1f m/s"), Z.vsFpm * 0.00508)});
	W.Add({TEXT("KURS"), FString::Printf(TEXT("%03d°"), FMath::RoundToInt32(Z.headingDeg) % 360), FString()});
	if (D.power != hw::PowerKind::None)
		W.Add({TEXT("SCHUB"), FString::Printf(TEXT("%.0f %%"), F.Steuerung().throttle * 100), Z.engineRunning ? TEXT("Triebwerk läuft") : TEXT("Triebwerk aus"), Z.engineRunning ? kHell : kSchlecht});
	if (D.hasFlaps) W.Add({TEXT("KLAPPEN"), FString::Printf(TEXT("%.0f %%"), Z.flapsPos * 100), D.retractableGear ? (Z.gearPos > 0.98 ? TEXT("Fahrwerk unten") : TEXT("Fahrwerk oben")) : TEXT("")});
	S.Hoch();
	double X = 24;
	const double Y = Gr.Y - 96;
	if (F.Kamera() != EHimKamera::Cockpit)
		for (const FWert& E : W)
		{
			S.Kasten({X, Y}, {158, 72}, kFeld);
			S.Hoch();
			S.Text(E.Name, {X + 12, Y + 14}, 10, kMatt, 0);
			S.Text(E.Wert, {X + 12, Y + 36}, 17, E.Farbe, 0, true);
			S.Text(E.Klein, {X + 12, Y + 58}, 11, kMatt, 0);
			X += 164;
		}

	// ---- Wetter, Uhr, Modus oben rechts ----
	const AHimWetter& H = *Modus->Himmel();
	const hw::WeatherReport& B = H.Bericht();
	const FString Zeilen[] = {
		H.Uhrzeit() + TEXT(" Uhr   ") + ZuFString(H.Zustand().text),
		FString::Printf(TEXT("Wind %03.0f° mit %.0f kt   %.0f °C"), hw::Wrap360(B.windFromDeg), B.windKt, B.temperatureC),
		H.Quelle(),
		FString(Sp.Einstellungen.bRealismus ? TEXT("Realismus-Modus") : TEXT("Einsteiger-Modus")) + (F.ApZiele().master ? TEXT("   AUTOPILOT") : TEXT("")) + (F.Mausmodus() ? TEXT("   MAUSSTEUERUNG") : TEXT(""))};
	S.Kasten({Gr.X - 344, 20}, {324, 102}, kFeld);
	S.Hoch();
	for (int32 i = 0; i < 4; ++i) S.Text(Zeilen[i], {Gr.X - 34, 38 + i * 22.0}, i == 0 ? 14 : 11, i == 0 ? kHell : kMatt, 1, i == 0);
	if (Modus->Erde()->OhneSchluessel()) S.Text(TEXT("Kein Cesium-Schlüssel: Landschaft fehlt (Einstellungen > Landschaft)"), {Gr.X - 34, 138}, 12, kAkzent, 1, true);

	// ---- Mission oben links ----
	const hw::MissionRunner& L = Modus->Mission();
	if (L.Status() == hw::MissionStatus::Running && L.ActiveStep())
	{
		const hw::MissionStep& St = *L.ActiveStep();
		const FString Text = ZuFString(St.text), Titel = ZuFString(L.Current().title) + FString::Printf(TEXT("   %d/%d"), L.StepIndex() + 1, static_cast<int32>(L.Current().steps.size()));
		// einfacher Umbruch
		TArray<FString> Worte, Umbruch;
		Text.ParseIntoArray(Worte, TEXT(" "));
		FString Z1;
		for (const FString& Wo : Worte)
		{
			if (FHimStift::Breite(Z1 + TEXT(" ") + Wo, 15) > 460) { Umbruch.Add(Z1); Z1 = Wo; }
			else Z1 += (Z1.IsEmpty() ? TEXT("") : TEXT(" ")) + Wo;
		}
		if (!Z1.IsEmpty()) Umbruch.Add(Z1);
		hw::LatLon Ziel;
		const bool bZiel = L.TargetPosition(Sp.Flughaefen, Ziel);
		const bool bHalten = L.HoldProgress() > 0.0, bUhr = L.TimeLeftS() >= 0;
		const double Hoehe = 48 + Umbruch.Num() * 24 + (bZiel ? 40 : 0) + (bHalten ? 18 : 0);
		S.Kasten({20, 20}, {500, Hoehe}, kFeld);
		S.Hoch();
		S.Text(Titel, {36, 38}, 12, kAkzent, 0, true);
		if (bUhr) S.Text(Zeit(L.TimeLeftS()), {504, 38}, 15, L.TimeLeftS() < 60 ? kSchlecht : kHell, 1, true);
		double YY = 64;
		for (const FString& U : Umbruch) { S.Text(U, {36, YY}, 15, kHell, 0); YY += 24; }
		if (bHalten)
		{
			S.Kasten({36, YY - 6}, {468, 8}, FLinearColor(0.1f, 0.12f, 0.13f));
			S.Hoch();
			S.Kasten({36, YY - 6}, {468 * FMath::Clamp(L.HoldProgress(), 0.0, 1.0), 8}, kGut);
			YY += 18;
		}
		if (bZiel)
		{
			const double Kurs = hw::BearingDeg(Z.pos, Ziel), Weg = hw::DistanceM(Z.pos, Ziel);
			const FVector2D M(52, YY + 8);
			const double R = hw::AngleDiff(Kurs, Z.headingDeg);
			S.Hoch();
			S.Flaeche({FHimStift::Kreis(M, 15, R), FHimStift::Kreis(M, 13, R + 145), FHimStift::Kreis(M, 5, R + 180), FHimStift::Kreis(M, 13, R - 145)}, kAkzent);
			S.Text(FString::Printf(TEXT("Ziel: Kurs %03d°, noch %.1f km"), FMath::RoundToInt32(Kurs) % 360, Weg / 1000.0), {78, YY + 8}, 14, kHell, 0, true);
		}
	}

	// ---- Landebewertung ----
	if (Modus->LandungSeit() < 12.f)
	{
		const hw::LandingScore& P = Modus->LetzteLandung();
		const double Hoehe = 116 + 22.0 * static_cast<double>(P.remarks.size()), X0 = Gr.X / 2 - 290, Y0 = Gr.Y * 0.32;
		S.Hoch();
		S.Kasten({X0, Y0}, {580, Hoehe}, FLinearColor(0.008f, 0.018f, 0.028f, 0.88f));
		S.Hoch();
		S.Text(ZuFString(P.grade) + FString::Printf(TEXT("   %d Punkte"), P.points), {Gr.X / 2, Y0 + 28}, 21, P.points >= 50 ? kGut : kAkzent, 0.5, true);
		for (int32 i = 0; i < 5; ++i)
		{
			const FVector2D M(Gr.X / 2 + (i - 2) * 28.0, Y0 + 58);
			TArray<FVector2D> Zacken{M};
			for (int32 k = 0; k <= 10; ++k) Zacken.Add(FHimStift::Kreis(M, k % 2 ? 5.0 : 12.0, k * 36.0));
			S.Flaeche(Zacken, i < P.stars ? kAkzent : FLinearColor(0.12f, 0.14f, 0.15f));
		}
		S.Text(FString::Printf(TEXT("Sinkrate %.0f ft/min    Mittellinie %.1f m    %.1f g"), P.sinkFpm, FMath::Abs(P.centerlineM), P.peakG), {Gr.X / 2, Y0 + 88}, 13, kHell);
		for (size_t i = 0; i < P.remarks.size(); ++i) S.Text(ZuFString(P.remarks[i]), {Gr.X / 2, Y0 + 112 + 22.0 * static_cast<double>(i)}, 12, kMatt);
	}
	return Ebene;
}
