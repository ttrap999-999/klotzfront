#include "HimSchluessel.h"
#include "HimTypen.h"
#include "HAL/PlatformMisc.h"
#include "HAL/PlatformProcess.h"
#include "HAL/FileManager.h"
#include "Misc/FileHelper.h"
#include "Misc/Paths.h"

FString HimDatenOrdner()
{
	return FPaths::ConvertRelativePathToFull(FPaths::ProjectContentDir() / TEXT("Flugdaten"));
}

FString FHimSchluessel::Datei()
{
	return FString(FPlatformProcess::UserSettingsDir()) / TEXT("Himmelsweit") / TEXT("schluessel.ini");
}

FString FHimSchluessel::Lese(const FString& Name)
{
	const FString Umgebung = FPlatformMisc::GetEnvironmentVariable(*Name);
	if (!Umgebung.IsEmpty()) return Umgebung.TrimStartAndEnd();
	TArray<FString> Zeilen;
	FFileHelper::LoadFileToStringArray(Zeilen, *Datei());
	for (const FString& Z : Zeilen)
	{
		FString Links, Rechts;
		if (Z.Split(TEXT("="), &Links, &Rechts) && Links.TrimStartAndEnd() == Name) return Rechts.TrimStartAndEnd();
	}
	return FString();
}

bool FHimSchluessel::Schreibe(const FString& Name, const FString& Wert)
{
	TArray<FString> Zeilen;
	FFileHelper::LoadFileToStringArray(Zeilen, *Datei());
	Zeilen.RemoveAll([&](const FString& Z) { return Z.StartsWith(Name + TEXT("=")) || Z.IsEmpty(); });
	const FString Sauber = Wert.TrimStartAndEnd().Replace(TEXT("\n"), TEXT("")).Replace(TEXT("\r"), TEXT(""));
	if (!Sauber.IsEmpty()) Zeilen.Add(Name + TEXT("=") + Sauber);
	IFileManager::Get().MakeDirectory(*FPaths::GetPath(Datei()), true);
	return FFileHelper::SaveStringArrayToFile(Zeilen, *Datei(), FFileHelper::EEncodingOptions::ForceUTF8WithoutBOM);
}
