#pragma once
#include "CoreMinimal.h"
#include "HwGeo.h"
#include <string>
#include "HimTypen.generated.h"

DECLARE_LOG_CATEGORY_EXTERN(LogHimmelsweit, Log, All);

inline FString ZuFString(const std::string& S) { return FString(UTF8_TO_TCHAR(S.c_str())); }
inline FString ZuFString(const char* S) { return FString(UTF8_TO_TCHAR(S)); }
inline std::string ZuStd(const FString& S) { return std::string(TCHAR_TO_UTF8(*S)); }
inline FText ZuFText(const std::string& S) { return FText::FromString(ZuFString(S)); }

/** Ordner Content/Flugdaten (im fertigen Spiel als normale Dateien daneben). */
FString HimDatenOrdner();

UENUM(BlueprintType)
enum class EHimQualitaet : uint8 { Niedrig, Mittel, Hoch, Ultra };

UENUM(BlueprintType)
enum class EHimHochskalierung : uint8 { TSR, DLSS };

UENUM(BlueprintType)
enum class EHimWetterwahl : uint8 { Echt, Klar, Heiter, Bedeckt, Regen, Schnee, Gewitter };

UENUM(BlueprintType)
enum class EHimKamera : uint8 { Cockpit, Aussen, Frei };

UENUM(BlueprintType)
enum class EHimGelaende : uint8 { Satellit, GooglePhotorealistisch };

USTRUCT(BlueprintType)
struct FHimEinstellungen
{
	GENERATED_BODY()

	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") EHimQualitaet Qualitaet = EHimQualitaet::Hoch;
	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") EHimHochskalierung Hochskalierung = EHimHochskalierung::TSR;
	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") EHimGelaende Gelaende = EHimGelaende::Satellit;
	/** 0 = unbegrenzt */
	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") int32 BilderProSekunde = 60;
	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") bool bRealismus = false;
	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") float Lautstaerke = 0.8f;
	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") float Totzone = 0.08f;
	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") float Kennlinie = 0.35f;
	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") bool bVollbild = true;
	/** Joystickachsen des RawInput-Plugins liefern 0..1 statt -1..1 */
	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") bool bJoystickNullBisEins = true;
};

/** Beschreibt den naechsten Flug; wird im Menue gefuellt. */
USTRUCT(BlueprintType)
struct FHimFlugplan
{
	GENERATED_BODY()

	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") FString Flugzeug = TEXT("wolkenreiter");
	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") FString Flughafen = TEXT("EDGS");
	/** -1 = nach Wind waehlen, sonst Bahn * 2 + Ende */
	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") int32 Bahnende = -1;
	/** > 0: Start in der Luft (m ueber Grund) */
	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") float LuftstartHoehe = 0.f;
	/** true: Startpunkt ist FreierStart statt Flughafen */
	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") bool bFreierPunkt = false;
	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") FVector2D FreierStart = FVector2D::ZeroVector; // Laenge, Breite
	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") EHimWetterwahl Wetter = EHimWetterwahl::Echt;
	/** < 0: echte Uhrzeit, sonst Ortszeit in Stunden */
	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") float Ortszeit = -1.f;
	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") bool bTriebwerkAn = true;
	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") FString Mission;
};
