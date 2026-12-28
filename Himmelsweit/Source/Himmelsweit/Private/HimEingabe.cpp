#include "HimEingabe.h"
#include "HimTypen.h"
#include "HwGame.h"
#include "GameFramework/PlayerController.h"

FHimEingabe::FHimEingabe() { Standard(); }

void FHimEingabe::Standard()
{
	Bindungen.SetNum(static_cast<int32>(EHimAktion::Anzahl));
	Taste.Init(0.f, Bindungen.Num());
	const auto A = [this](EHimAktion Akt, const TCHAR* Name, const TCHAR* Titel, FKey Plus, FKey Minus, FKey Achse, bool bUm = false)
	{
		FHimBindung B;
		B.Aktion = Akt; B.Name = Name; B.Titel = Titel; B.bAchse = true; B.Plus = Plus; B.Minus = Minus; B.Achse = Achse; B.bUmkehren = bUm;
		Bindungen[static_cast<int32>(Akt)] = B;
	};
	const auto T = [this](EHimAktion Akt, const TCHAR* Name, const TCHAR* Titel, FKey Taste1, FKey Pad = FKey())
	{
		FHimBindung B;
		B.Aktion = Akt; B.Name = Name; B.Titel = Titel; B.Plus = Taste1; B.PadPlus = Pad;
		Bindungen[static_cast<int32>(Akt)] = B;
	};
	using E = EHimAktion;
	A(E::Querruder, TEXT("Querruder"), TEXT("Rollen (rechts / links)"), EKeys::D, EKeys::A, EKeys::Gamepad_LeftX);
	A(E::Hoehenruder, TEXT("Hoehenruder"), TEXT("Nase (hoch / runter)"), EKeys::S, EKeys::W, EKeys::Gamepad_LeftY, true);
	A(E::Seitenruder, TEXT("Seitenruder"), TEXT("Seitenruder (rechts / links)"), EKeys::E, EKeys::Q, FKey());
	Finde(E::Seitenruder).PadPlus = EKeys::Gamepad_RightShoulder;
	Finde(E::Seitenruder).PadMinus = EKeys::Gamepad_LeftShoulder;
	A(E::Schub, TEXT("Schub"), TEXT("Schub (mehr / weniger)"), EKeys::LeftShift, EKeys::LeftControl, FKey());
	Finde(E::Schub).PadPlus = EKeys::Gamepad_RightTrigger;
	Finde(E::Schub).PadMinus = EKeys::Gamepad_LeftTrigger;
	A(E::SchubHebel, TEXT("SchubHebel"), TEXT("Schubhebel (Joystickachse)"), FKey(), FKey(), FKey());
	A(E::BlickX, TEXT("BlickX"), TEXT("Blick (rechts / links)"), EKeys::Right, EKeys::Left, EKeys::Gamepad_RightX);
	A(E::BlickY, TEXT("BlickY"), TEXT("Blick (hoch / runter)"), EKeys::Up, EKeys::Down, EKeys::Gamepad_RightY);
	A(E::FreiVor, TEXT("FreiVor"), TEXT("Freie Kamera (vor / zurück)"), EKeys::I, EKeys::K, FKey());
	A(E::FreiSeite, TEXT("FreiSeite"), TEXT("Freie Kamera (rechts / links)"), EKeys::L, EKeys::J, FKey());
	A(E::FreiHoch, TEXT("FreiHoch"), TEXT("Freie Kamera (hoch / runter)"), EKeys::O, EKeys::U, FKey());
	T(E::Bremse, TEXT("Bremse"), TEXT("Radbremse"), EKeys::B, EKeys::Gamepad_FaceButton_Bottom);
	T(E::Parkbremse, TEXT("Parkbremse"), TEXT("Parkbremse"), EKeys::P);
	T(E::KlappenRaus, TEXT("KlappenRaus"), TEXT("Klappen ausfahren"), EKeys::F, EKeys::Gamepad_DPad_Down);
	T(E::KlappenRein, TEXT("KlappenRein"), TEXT("Klappen einfahren"), EKeys::R, EKeys::Gamepad_DPad_Up);
	T(E::Fahrwerk, TEXT("Fahrwerk"), TEXT("Fahrwerk"), EKeys::G, EKeys::Gamepad_FaceButton_Right);
	T(E::Bremsklappen, TEXT("Bremsklappen"), TEXT("Bremsklappen (halten)"), EKeys::X, EKeys::Gamepad_FaceButton_Left);
	T(E::TrimmHoch, TEXT("TrimmHoch"), TEXT("Trimmung Nase hoch"), EKeys::PageDown, EKeys::Gamepad_DPad_Right);
	T(E::TrimmTief, TEXT("TrimmTief"), TEXT("Trimmung Nase runter"), EKeys::PageUp, EKeys::Gamepad_DPad_Left);
	T(E::Triebwerk, TEXT("Triebwerk"), TEXT("Triebwerk an / aus (automatisch)"), EKeys::T);
	T(E::Anlasser, TEXT("Anlasser"), TEXT("Anlasser (halten)"), EKeys::Y);
	T(E::Licht, TEXT("Licht"), TEXT("Lichter"), EKeys::N);
	T(E::Autopilot, TEXT("Autopilot"), TEXT("Autopilot"), EKeys::Z, EKeys::Gamepad_FaceButton_Top);
	T(E::ApHoeheHoch, TEXT("ApHoeheHoch"), TEXT("Autopilot Höhe +"), EKeys::NumPadNine);
	T(E::ApHoeheTief, TEXT("ApHoeheTief"), TEXT("Autopilot Höhe -"), EKeys::NumPadThree);
	T(E::ApKursRechts, TEXT("ApKursRechts"), TEXT("Autopilot Kurs +"), EKeys::NumPadSix);
	T(E::ApKursLinks, TEXT("ApKursLinks"), TEXT("Autopilot Kurs -"), EKeys::NumPadFour);
	T(E::ApFahrtHoch, TEXT("ApFahrtHoch"), TEXT("Autopilot Geschwindigkeit +"), EKeys::NumPadEight);
	T(E::ApFahrtTief, TEXT("ApFahrtTief"), TEXT("Autopilot Geschwindigkeit -"), EKeys::NumPadTwo);
	T(E::Kamera, TEXT("Kamera"), TEXT("Kamera wechseln"), EKeys::C, EKeys::Gamepad_Special_Left);
	T(E::Maussteuerung, TEXT("Maussteuerung"), TEXT("Mit der Maus steuern an / aus"), EKeys::M);
	T(E::Zoom, TEXT("Zoom"), TEXT("Heranzoomen (halten)"), EKeys::V, EKeys::Gamepad_RightThumbstick);
	T(E::Pause, TEXT("Pause"), TEXT("Pause / Menü"), EKeys::Escape, EKeys::Gamepad_Special_Right);
	T(E::Neustart, TEXT("Neustart"), TEXT("Flug neu starten"), EKeys::BackSpace);
	T(E::Anzeige, TEXT("Anzeige"), TEXT("Anzeigen ein / aus"), EKeys::H);
}

float FHimEingabe::Analog(const APlayerController* PC, const FKey& K, const FHimEinstellungen& E)
{
	if (!K.IsValid()) return 0.f;
	float V = PC->GetInputAnalogKeyState(K);
	if (E.bJoystickNullBisEins && K.GetFName().ToString().StartsWith(TEXT("GenericUSBController_Axis"))) V = V * 2.f - 1.f;
	return V;
}

float FHimEingabe::Achse(const APlayerController* PC, EHimAktion A, float Dt, const FHimEinstellungen& E)
{
	const FHimBindung& B = Finde(A);
	const auto An = [PC](const FKey& K) { return K.IsValid() && PC->IsInputKeyDown(K); };
	float Ziel = 0.f;
	if (An(B.Plus)) Ziel += 1.f;
	if (An(B.Minus)) Ziel -= 1.f;
	// Analoge Schultertasten am Gamepad liefern Zwischenwerte
	if (B.PadPlus.IsValid()) Ziel += B.PadPlus == EKeys::Gamepad_RightTrigger ? PC->GetInputAnalogKeyState(EKeys::Gamepad_RightTriggerAxis) : (An(B.PadPlus) ? 1.f : 0.f);
	if (B.PadMinus.IsValid()) Ziel -= B.PadMinus == EKeys::Gamepad_LeftTrigger ? PC->GetInputAnalogKeyState(EKeys::Gamepad_LeftTriggerAxis) : (An(B.PadMinus) ? 1.f : 0.f);
	Ziel = FMath::Clamp(Ziel, -1.f, 1.f);
	float& T = Taste[static_cast<int32>(A)];
	// Tasten nicht schlagartig, sondern in rund 0,4 s auf Vollausschlag; loslassen zentriert schneller
	T = FMath::FInterpConstantTo(T, Ziel, Dt, FMath::Abs(Ziel) > 0.01f ? 2.6f : 4.5f);
	const float Achsenwert = static_cast<float>(hw::ShapeAxis(Analog(PC, B.Achse, E), E.Totzone, E.Kennlinie, B.bUmkehren));
	return FMath::Clamp(T + Achsenwert, -1.f, 1.f);
}

bool FHimEingabe::Hebel(const APlayerController* PC, EHimAktion A, const FHimEinstellungen& E, float& Wert)
{
	const FHimBindung& B = Finde(A);
	if (!B.Achse.IsValid()) return false;
	float V = Analog(PC, B.Achse, E) * (B.bUmkehren ? -1.f : 1.f);
	// Erst uebernehmen, wenn der Hebel wirklich bewegt wurde - sonst springt der Schub beim Start
	if (!bHebelGelesen) { HebelStart = V; bHebelGelesen = true; }
	if (FMath::Abs(V - HebelStart) > 0.05f) bHebelAktiv = true;
	Wert = FMath::Clamp(V * 0.5f + 0.5f, 0.f, 1.f);
	return bHebelAktiv;
}

bool FHimEingabe::Gehalten(const APlayerController* PC, EHimAktion A) const
{
	const FHimBindung& B = Bindungen[static_cast<int32>(A)];
	return (B.Plus.IsValid() && PC->IsInputKeyDown(B.Plus)) || (B.PadPlus.IsValid() && PC->IsInputKeyDown(B.PadPlus));
}

bool FHimEingabe::Gedrueckt(const APlayerController* PC, EHimAktion A) const
{
	const FHimBindung& B = Bindungen[static_cast<int32>(A)];
	return (B.Plus.IsValid() && PC->WasInputKeyJustPressed(B.Plus)) || (B.PadPlus.IsValid() && PC->WasInputKeyJustPressed(B.PadPlus));
}

TMap<FString, FString> FHimEingabe::Speichern() const
{
	TMap<FString, FString> M;
	const auto N = [](const FKey& K) { return K.IsValid() ? K.GetFName().ToString() : FString(TEXT("-")); };
	for (const FHimBindung& B : Bindungen)
		M.Add(B.Name, FString::Join(TArray<FString>{N(B.Plus), N(B.Minus), N(B.PadPlus), N(B.PadMinus), N(B.Achse), B.bUmkehren ? TEXT("1") : TEXT("0")}, TEXT("|")));
	return M;
}

void FHimEingabe::Laden(const TMap<FString, FString>& Daten)
{
	for (FHimBindung& B : Bindungen)
	{
		const FString* S = Daten.Find(B.Name);
		TArray<FString> T;
		if (!S || S->ParseIntoArray(T, TEXT("|"), false) != 6) continue;
		const auto K = [](const FString& N) { return N == TEXT("-") ? FKey() : FKey(*N); };
		B.Plus = K(T[0]); B.Minus = K(T[1]); B.PadPlus = K(T[2]); B.PadMinus = K(T[3]); B.Achse = K(T[4]); B.bUmkehren = T[5] == TEXT("1");
	}
}
