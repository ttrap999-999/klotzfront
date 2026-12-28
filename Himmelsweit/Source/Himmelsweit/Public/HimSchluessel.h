#pragma once
#include "CoreMinimal.h"

/**
 * Zugangsschluessel liegen niemals im Projekt, sondern im Windows-Benutzerordner:
 *   %LOCALAPPDATA%\Himmelsweit\schluessel.ini
 * Umgebungsvariablen haben Vorrang. Schluessel werden nie protokolliert.
 */
struct FHimSchluessel
{
	/** Name z. B. "CESIUM_ION_TOKEN" */
	static FString Lese(const FString& Name);
	static bool Schreibe(const FString& Name, const FString& Wert);
	static FString Datei();
	static bool Vorhanden(const FString& Name) { return !Lese(Name).IsEmpty(); }
};
#define HIM_CESIUM_SCHLUESSEL TEXT("CESIUM_ION_TOKEN")
