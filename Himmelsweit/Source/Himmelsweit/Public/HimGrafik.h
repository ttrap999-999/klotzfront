#pragma once
#include "CoreMinimal.h"
#include "HimTypen.h"

struct FHimKachelwerte
{
	double Bildschirmfehler = 16;
	int64 Zwischenspeicher = 1024ll * 1024 * 1024;
	int32 GleichzeitigeLadevorgaenge = 20;
};

struct FHimGrafik
{
	static void Anwenden(const FHimEinstellungen& E);
	static FHimKachelwerte Kacheln(EHimQualitaet Q, bool bGoogle);
	static bool DlssVorhanden();
	static int32 Niederschlagsteile(EHimQualitaet Q);
};
