#pragma once
#include "CoreMinimal.h"
#include "Materials/MaterialInstanceDynamic.h"

/**
 * Laedt die Materialien aus /Game/Himmelsweit/Materialien (angelegt von Content/Python/himmelsweit_einrichten.py).
 * Fehlen sie, wird ein Engine-Material benutzt, damit das Spiel trotzdem laeuft.
 */
struct FHimMaterial
{
	static UMaterialInterface* Basis(const TCHAR* Name);
	static UMaterialInstanceDynamic* Neu(UObject* Besitzer, FLinearColor Farbe, float Rauheit = 0.6f, float Metall = 0.f, float Leuchten = 0.f);
	static UMaterialInstanceDynamic* Glas(UObject* Besitzer, FLinearColor Farbe, float Deckkraft);
};
