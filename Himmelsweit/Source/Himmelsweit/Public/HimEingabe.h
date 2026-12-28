#pragma once
#include "CoreMinimal.h"
#include "InputCoreTypes.h"

class APlayerController;
struct FHimEinstellungen;

enum class EHimAktion : uint8
{
	// Achsen
	Querruder, Hoehenruder, Seitenruder, Schub, SchubHebel, BlickX, BlickY, FreiVor, FreiSeite, FreiHoch,
	// Tasten
	Bremse, Parkbremse, KlappenRaus, KlappenRein, Fahrwerk, Bremsklappen, TrimmHoch, TrimmTief, Triebwerk, Anlasser, Licht,
	Autopilot, ApHoeheHoch, ApHoeheTief, ApKursRechts, ApKursLinks, ApFahrtHoch, ApFahrtTief,
	Kamera, Maussteuerung, Zoom, Pause, Neustart, Anzeige,
	Anzahl
};

/** Eine Zeile der Belegung. Jede Spalte ist frei waehlbar. */
struct FHimBindung
{
	EHimAktion Aktion = EHimAktion::Anzahl;
	FString Titel;
	bool bAchse = false;
	FKey Plus, Minus;       // Tastatur/Maustaste (Tasten nutzen nur Plus)
	FKey PadPlus, PadMinus; // Gamepad/Joystickknopf
	FKey Achse;             // analoge Achse
	bool bUmkehren = false;
	/** Interner Name fuer das Speichern */
	FString Name;
};

/** Liest alle Geraete selbst aus. Dadurch ist jede Taste, jeder Knopf und jede Achse belegbar. */
class FHimEingabe
{
public:
	FHimEingabe();
	void Standard();
	TArray<FHimBindung>& Alle() { return Bindungen; }
	FHimBindung& Finde(EHimAktion A) { return Bindungen[static_cast<int32>(A)]; }

	/** -1..1, geglaettet fuer Tasten, mit Totzone und Kennlinie fuer Achsen. */
	float Achse(const APlayerController* PC, EHimAktion A, float Dt, const FHimEinstellungen& E);
	/** Rohwert der analogen Achse, falls belegt (Schubhebel); false, wenn noch nie bewegt. */
	bool Hebel(const APlayerController* PC, EHimAktion A, const FHimEinstellungen& E, float& Wert);
	bool Gehalten(const APlayerController* PC, EHimAktion A) const;
	bool Gedrueckt(const APlayerController* PC, EHimAktion A) const;

	TMap<FString, FString> Speichern() const;
	void Laden(const TMap<FString, FString>& Daten);

private:
	static float Analog(const APlayerController* PC, const FKey& K, const FHimEinstellungen& E);
	TArray<FHimBindung> Bindungen;
	TArray<float> Taste;
	float HebelStart = 0.f;
	bool bHebelGelesen = false, bHebelAktiv = false;
};
