#include "HimGrafik.h"
#include "GameFramework/GameUserSettings.h"
#include "HAL/IConsoleManager.h"
#include "Engine/Engine.h"

namespace
{
void Setze(const TCHAR* Name, float Wert)
{
	if (IConsoleVariable* V = IConsoleManager::Get().FindConsoleVariable(Name)) V->Set(Wert, ECVF_SetByGameOverride);
}
} // namespace

bool FHimGrafik::DlssVorhanden() { return IConsoleManager::Get().FindConsoleVariable(TEXT("r.NGX.DLSS.Enable")) != nullptr; }

void FHimGrafik::Anwenden(const FHimEinstellungen& E)
{
	UGameUserSettings* S = GEngine ? GEngine->GetGameUserSettings() : nullptr;
	if (!S) return;
	const int32 Q = static_cast<int32>(E.Qualitaet); // 0..3 entspricht den Engine-Stufen Niedrig..Episch
	S->SetOverallScalabilityLevel(Q);
	S->SetFrameRateLimit(E.BilderProSekunde > 0 ? E.BilderProSekunde : 0.f);
	S->SetFullscreenMode(E.bVollbild ? EWindowMode::WindowedFullscreen : EWindowMode::Windowed);
	S->ApplySettings(false);

	// Interne Aufloesung vor dem Hochskalieren. "Hoch" ist auf 60 Bilder in Full HD mit einer Mittelklassekarte ausgelegt.
	static const float Prozent[] = {58.f, 63.f, 67.f, 85.f};
	Setze(TEXT("r.ScreenPercentage"), Prozent[Q]);
	const bool bDlss = E.Hochskalierung == EHimHochskalierung::DLSS && DlssVorhanden();
	Setze(TEXT("r.AntiAliasingMethod"), 4.f); // TSR; DLSS ersetzt es, wenn aktiv
	Setze(TEXT("r.NGX.DLSS.Enable"), bDlss ? 1.f : 0.f);

	// Lumen: Niedrig ohne, Mittel sparsam, ab Hoch voll
	Setze(TEXT("r.DynamicGlobalIlluminationMethod"), Q == 0 ? 0.f : 1.f);
	Setze(TEXT("r.ReflectionMethod"), Q == 0 ? 2.f : 1.f);
	Setze(TEXT("r.Lumen.HardwareRayTracing"), Q == 3 ? 1.f : 0.f);
	Setze(TEXT("r.Lumen.ScreenProbeGather.DownsampleFactor"), Q >= 3 ? 16.f : 32.f);
	Setze(TEXT("r.Shadow.Virtual.Enable"), Q == 0 ? 0.f : 1.f);

	// Wolken: groesster Einzelposten im Himmel
	static const float Strahl[] = {48.f, 96.f, 160.f, 384.f};
	Setze(TEXT("r.VolumetricCloud"), 1.f);
	Setze(TEXT("r.VolumetricCloud.ViewRaySampleMaxCount"), Strahl[Q]);
	Setze(TEXT("r.VolumetricCloud.Shadow.ViewRaySampleMaxCount"), Q >= 2 ? 48.f : 24.f);
	Setze(TEXT("r.VolumetricRenderTarget"), 1.f);
	Setze(TEXT("r.VolumetricRenderTarget.Mode"), Q == 3 ? 0.f : 3.f);
	Setze(TEXT("r.VolumetricFog"), Q >= 2 ? 1.f : 0.f);
	Setze(TEXT("r.SkyAtmosphere.FastSkyLUT"), Q == 3 ? 0.f : 1.f);
	Setze(TEXT("r.SkyLight.RealTimeReflectionCapture.TimeSlice"), 1.f);
	S->SaveSettings();
}

FHimKachelwerte FHimGrafik::Kacheln(EHimQualitaet Q, bool bGoogle)
{
	static const double Fehler[] = {32, 22, 16, 9};
	static const int64 Megabyte[] = {768, 1024, 1536, 3072};
	static const int32 Laden[] = {12, 16, 20, 28};
	const int32 i = static_cast<int32>(Q);
	FHimKachelwerte W;
	W.Bildschirmfehler = Fehler[i] * (bGoogle ? 1.25 : 1.0); // Google-Kacheln enthalten Gebaeude und sind schwerer
	W.Zwischenspeicher = Megabyte[i] * 1024 * 1024;
	W.GleichzeitigeLadevorgaenge = Laden[i];
	return W;
}

int32 FHimGrafik::Niederschlagsteile(EHimQualitaet Q)
{
	static const int32 N[] = {300, 600, 1000, 1800};
	return N[static_cast<int32>(Q)];
}
