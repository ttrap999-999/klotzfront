#include "HimWetter.h"
#include "HimGrafik.h"
#include "HimMaterial.h"
#include "HimSpielinstanz.h"
#include "HimWelt.h"
#include "CesiumSunSky.h"
#include "Camera/PlayerCameraManager.h"
#include "Components/DirectionalLightComponent.h"
#include "Components/ExponentialHeightFogComponent.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Components/PostProcessComponent.h"
#include "Components/VolumetricCloudComponent.h"
#include "Engine/StaticMesh.h"
#include "HttpModule.h"
#include "Interfaces/IHttpRequest.h"
#include "Interfaces/IHttpResponse.h"
#include "Kismet/GameplayStatics.h"
#include "Misc/DateTime.h"

namespace
{
constexpr double kAbrufAlle = 600.0;      // s
constexpr double kAbrufAbstand = 40000.0; // m
const FVector kKasten(2200, 2200, 1400);  // cm, halber Niederschlagsraum um die Kamera
} // namespace

AHimWetter::AHimWetter()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.TickGroup = TG_PostUpdateWork; // nach Flugzeug und Kamera
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Wurzel"));

	Nebel = CreateDefaultSubobject<UExponentialHeightFogComponent>(TEXT("Nebel"));
	Nebel->SetupAttachment(RootComponent);
	Wolken = CreateDefaultSubobject<UVolumetricCloudComponent>(TEXT("Wolken"));
	Wolken->SetupAttachment(RootComponent);

	Mondlicht = CreateDefaultSubobject<UDirectionalLightComponent>(TEXT("Mondlicht"));
	Mondlicht->SetupAttachment(RootComponent);
	Mondlicht->SetMobility(EComponentMobility::Movable);
	Mondlicht->Intensity = 0.f;
	Mondlicht->LightColor = FColor(170, 195, 255);

	Blitzlicht = CreateDefaultSubobject<UDirectionalLightComponent>(TEXT("Blitzlicht"));
	Blitzlicht->SetupAttachment(RootComponent);
	Blitzlicht->SetMobility(EComponentMobility::Movable);
	Blitzlicht->Intensity = 0.f;
	Blitzlicht->LightColor = FColor(200, 215, 255);
	Blitzlicht->SetRelativeRotation(FRotator(-70, 40, 0));

	Belichtung = CreateDefaultSubobject<UPostProcessComponent>(TEXT("Belichtung"));
	Belichtung->SetupAttachment(RootComponent);
	Belichtung->bUnbound = true;
	FPostProcessSettings& P = Belichtung->Settings;
	P.bOverride_AutoExposureMinBrightness = true;
	P.AutoExposureMinBrightness = -2.f; // EV100: Nacht bleibt dunkel, aber Lichter sind sichtbar
	P.bOverride_AutoExposureMaxBrightness = true;
	P.AutoExposureMaxBrightness = 15.f;
	P.bOverride_AutoExposureSpeedUp = true;
	P.AutoExposureSpeedUp = 4.f;
	P.bOverride_AutoExposureSpeedDown = true;
	P.AutoExposureSpeedDown = 2.f;
	P.bOverride_MotionBlurAmount = true;
	P.MotionBlurAmount = 0.f;

	Tropfen = CreateDefaultSubobject<UInstancedStaticMeshComponent>(TEXT("Niederschlag"));
	Tropfen->SetupAttachment(RootComponent);
	Tropfen->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Tropfen->SetCastShadow(false);
	Tropfen->bAffectDistanceFieldLighting = false;
	Tropfen->SetVisibility(false);
}

void AHimWetter::BeginPlay()
{
	Super::BeginPlay();
	Mondlicht->SetAtmosphereSunLight(true);
	Mondlicht->SetAtmosphereSunLightIndex(1);
	Mondlicht->SetCastShadows(false);
	Blitzlicht->SetAtmosphereSunLight(false);
	Blitzlicht->SetCastShadows(false);
	SonneHimmel = GetWorld()->SpawnActor<ACesiumSunSky>();
	Sonnenlicht = SonneHimmel->FindComponentByClass<UDirectionalLightComponent>();
	if (Sonnenlicht) Sonnenlicht->SetCastCloudShadows(true);

	Tropfen->SetStaticMesh(LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube")));
	Tropfen->SetMaterial(0, FHimMaterial::Glas(this, FLinearColor(0.75f, 0.8f, 0.88f), 0.28f));

	// Eigenes Wolkenmaterial, falls eingerichtet; sonst bleibt das der Engine
	if (UMaterialInterface* M = FHimMaterial::Basis(TEXT("M_HimWolken")))
	{
		WolkenMaterial = UMaterialInstanceDynamic::Create(M, this);
		Wolken->SetMaterial(WolkenMaterial);
	}
}

void AHimWetter::Einrichten(AHimWelt* W, EHimWetterwahl Wahl, float Stunden, hw::LatLon Ort)
{
	Welt = W;
	Position = Ort;
	Welt->UrsprungVersetzt.AddWeakLambda(this, [this](const FVector2D& V) { WolkenVersatz += V; });
	bErstesWetter = true;
	SetzeWahl(Wahl);
	SetzeOrtszeit(Stunden);
}

void AHimWetter::SetzeWahl(EHimWetterwahl Wahl)
{
	Auswahl = Wahl;
	if (Wahl == EHimWetterwahl::Echt)
	{
		QuelleText = TEXT("Echtes Wetter wird geladen ...");
		Meldung = hw::MakePreset(hw::WeatherPreset::Fair);
		NaechsterAbruf = 0;
	}
	else
	{
		QuelleText = TEXT("Eingestelltes Wetter");
		Meldung = hw::MakePreset(static_cast<hw::WeatherPreset>(static_cast<int32>(Wahl) - 1));
	}
	Ziel = hw::Interpret(Meldung);
	if (bErstesWetter) Jetzt = Ziel;
}

void AHimWetter::SetzeOrtszeit(float Stunden)
{
	StartZeit = GetWorld()->GetTimeSeconds();
	const double Echt = static_cast<double>(FDateTime::UtcNow().ToUnixTimestamp());
	if (Stunden < 0.f) StartUnix = Echt;
	else
	{
		// Ortszeit ueber die Laenge in Weltzeit umrechnen; gleiches Datum wie heute
		const double Mitternacht = FMath::FloorToDouble(Echt / 86400.0) * 86400.0;
		StartUnix = Mitternacht + (Stunden - Position.lon / 15.0) * 3600.0;
	}
	SonneSeit = 99.f;
}

double AHimWetter::UnixJetzt() const { return StartUnix + GetWorld()->GetTimeSeconds() - StartZeit; }

FString AHimWetter::Uhrzeit() const
{
	// Zeitzone der Wettermeldung, sonst geografisch gerundet
	const double Zone = Auswahl == EHimWetterwahl::Echt && Meldung.utcOffsetH != 0 ? Meldung.utcOffsetH : FMath::RoundToDouble(Position.lon / 15.0);
	return FDateTime::FromUnixTimestamp(static_cast<int64>(UnixJetzt() + Zone * 3600.0)).ToString(TEXT("%H:%M"));
}

void AHimWetter::Abrufen()
{
	LetzterAbruf = Position;
	NaechsterAbruf = GetWorld()->GetTimeSeconds() + kAbrufAlle;
	const TSharedRef<IHttpRequest, ESPMode::ThreadSafe> R = FHttpModule::Get().CreateRequest();
	R->SetURL(ZuFString(hw::OpenMeteoUrl(Position)));
	R->SetVerb(TEXT("GET"));
	R->SetTimeout(12.f);
	R->OnProcessRequestComplete().BindWeakLambda(this, [this](FHttpRequestPtr, FHttpResponsePtr A, bool bOk)
	{
		if (Auswahl != EHimWetterwahl::Echt) return;
		hw::WeatherReport Neu;
		if (!bOk || !A.IsValid() || A->GetResponseCode() != 200 || !hw::ParseOpenMeteo(ZuStd(A->GetContentAsString()), Neu))
		{
			QuelleText = TEXT("Echtes Wetter nicht erreichbar - Ersatzwetter aktiv");
			NaechsterAbruf = GetWorld()->GetTimeSeconds() + 60.0;
			UE_LOG(LogHimmelsweit, Warning, TEXT("Wetterabruf fehlgeschlagen (Code %d)"), A.IsValid() ? A->GetResponseCode() : 0);
			return;
		}
		Meldung = Neu;
		Ziel = hw::Interpret(Neu);
		if (bErstesWetter) Jetzt = Ziel;
		bErstesWetter = false;
		QuelleText = TEXT("Wetterdaten: Open-Meteo.com");
	});
	R->ProcessRequest();
}

void AHimWetter::Tick(float Dt)
{
	Super::Tick(Dt);
	if (!Welt) return;
	if (Auswahl == EHimWetterwahl::Echt && (GetWorld()->GetTimeSeconds() >= NaechsterAbruf || hw::DistanceM(Position, LetzterAbruf) > kAbrufAbstand)) Abrufen();
	// Sanft ueberblenden (rund 20 s)
	Jetzt = hw::Blend(Jetzt, Ziel, FMath::Min(1.0, Dt / 6.0));
	SonneSeit += Dt;
	if (SonneSeit > 2.f) { SonneSeit = 0.f; SonneStellen(); }
	Himmel(Dt);
	Niederschlag(Dt);
	Blitz(Dt);
}

void AHimWetter::SonneStellen()
{
	const double Unix = UnixJetzt();
	Sonne = hw::ComputeSun(Unix, Position);
	const FDateTime Z = FDateTime::FromUnixTimestamp(static_cast<int64>(Unix));
	// Weltzeit direkt verwenden: keine Zeitzonen- oder Sommerzeitfehler
	SonneHimmel->TimeZone = 0.0;
	SonneHimmel->UseDaylightSavingTime = false;
	SonneHimmel->Year = Z.GetYear();
	SonneHimmel->Month = Z.GetMonth();
	SonneHimmel->Day = Z.GetDay();
	SonneHimmel->SolarTime = Z.GetTimeOfDay().GetTotalHours();
	SonneHimmel->UpdateSun();

	const double Nacht = 1.0 - hw::SmoothStep(-12, -2, Sonne.elevationDeg);
	Mondlicht->SetIntensity(static_cast<float>(0.6 * Nacht * (1.0 - 0.8 * Jetzt.cloudCover)));
	// Mond vereinfacht gegenueber der Sonne
	Mondlicht->SetWorldRotation(FRotator(-FMath::Clamp(-Sonne.elevationDeg, 25.0, 65.0), Sonne.azimuthDeg + 180.0 + 90.0, 0));
	if (Sonnenlicht) Sonnenlicht->SetIntensity(static_cast<float>(111000.0 * (1.0 - 0.85 * hw::SmoothStep(0.6, 1.0, Jetzt.cloudCover) * Jetzt.cloudDensity)));
}

void AHimWetter::Himmel(float)
{
	// Wolkenschicht (km ueber dem Boden des Himmelsmodells)
	const float Unten = static_cast<float>(FMath::Max(0.15, (Jetzt.cloudBaseM + Hoehe - Agl) / 1000.0));
	Wolken->SetLayerBottomAltitude(Unten);
	Wolken->SetLayerHeight(static_cast<float>(FMath::Max(0.4, (Jetzt.cloudTopM - Jetzt.cloudBaseM) / 1000.0)));
	Wolken->SetVisibility(Jetzt.cloudCover > 0.04);
	if (WolkenMaterial)
	{
		const double Wind = GetWorld()->GetTimeSeconds() * Meldung.windKt * hw::kKtToMs * 100.0;
		const double R = FMath::DegreesToRadians(Meldung.windFromDeg + 180.0 - 90.0);
		// Auf die Kachelgroesse der Textur begrenzen, sonst verliert die Grafikkarte Genauigkeit
		constexpr double Kachel = 1.2e6 * 8.0;
		const double X = FMath::Fmod(WolkenVersatz.X - FMath::Cos(R) * Wind, Kachel), Y = FMath::Fmod(WolkenVersatz.Y - FMath::Sin(R) * Wind, Kachel);
		WolkenMaterial->SetVectorParameterValue(TEXT("Versatz"), FLinearColor(static_cast<float>(X), static_cast<float>(Y), 0, 0));
		WolkenMaterial->SetScalarParameterValue(TEXT("Bedeckung"), static_cast<float>(Jetzt.cloudCover));
		WolkenMaterial->SetScalarParameterValue(TEXT("Dichte"), static_cast<float>(Jetzt.cloudDensity));
	}
	// Sichtweite: Koschmieder-Gesetz, Dichte = 3,9 / Sicht
	const double InWolke = Jetzt.cloudCover > 0.6 && Agl > Jetzt.cloudBaseM && Agl < Jetzt.cloudTopM ? hw::SmoothStep(0.6, 0.95, Jetzt.cloudCover) : 0.0;
	const double Sicht = hw::Lerp(Jetzt.visibilityM, 180.0, InWolke);
	Nebel->SetFogDensity(static_cast<float>(FMath::Clamp(3.9 / Sicht * 10.0, 0.0002, 0.25)));
	Nebel->SetFogHeightFalloff(InWolke > 0.1 ? 0.001f : 0.02f);
	Nebel->SetVolumetricFog(Jetzt.fog > 0.35);
	const double GrundZ = Welt->NachUnreal(Position, Hoehe - Agl).Z;
	Nebel->SetWorldLocation(FVector(0, 0, InWolke > 0.1 ? GrundZ + Agl * 100.0 : GrundZ));
}

void AHimWetter::Niederschlag(float Dt)
{
	const double Staerke = FMath::Max(Jetzt.rain, Jetzt.snow);
	const bool bAn = Staerke > 0.03 && Agl < Jetzt.cloudBaseM + 300.0;
	Tropfen->SetVisibility(bAn);
	const APlayerCameraManager* K = UGameplayStatics::GetPlayerCameraManager(this, 0);
	if (!bAn || !K) return;
	const UHimSpielinstanz* G = GetGameInstance<UHimSpielinstanz>();
	const int32 Max = FHimGrafik::Niederschlagsteile(G ? G->Einstellungen.Qualitaet : EHimQualitaet::Hoch);
	if (Teile.Num() != Max)
	{
		Teile.SetNum(Max);
		for (FVector& T : Teile) T = FVector(FMath::FRandRange(-1.0, 1.0), FMath::FRandRange(-1.0, 1.0), FMath::FRandRange(-1.0, 1.0)) * kKasten;
		Tropfen->ClearInstances();
		TArray<FTransform> Leer;
		Leer.Init(FTransform(FQuat::Identity, FVector::ZeroVector, FVector::ZeroVector), Max);
		Tropfen->AddInstances(Leer, false);
	}
	const bool bSchnee = Jetzt.snow > Jetzt.rain;
	const double R = FMath::DegreesToRadians(Meldung.windFromDeg + 180.0 - 90.0), W = Meldung.windKt * hw::kKtToMs;
	const FVector Fall(FMath::Cos(R) * W, FMath::Sin(R) * W, bSchnee ? -1.4 : -8.5);
	const FVector Relativ = (Fall - Tempo) * 100.0; // Bewegung der Tropfen aus Sicht des Flugzeugs
	const double V = Relativ.Size();
	const FQuat Q = FRotationMatrix::MakeFromX(Relativ.GetSafeNormal(UE_SMALL_NUMBER, FVector::DownVector)).ToQuat();
	// Tropfen werden durch die Belichtungszeit des Auges zu Strichen
	const FVector Groesse = bSchnee ? FVector(FMath::Clamp(V * 0.004, 1.2, 40.0), 1.2, 1.2) / 100.0 : FVector(FMath::Clamp(V * 0.018, 8.0, 120.0), 0.22, 0.22) / 100.0;
	const FVector Mitte = K->GetCameraLocation();
	const int32 Sichtbar = FMath::RoundToInt32(Max * FMath::Clamp(0.25 + Staerke, 0.0, 1.0));
	const auto Um = [](double X, double H) { X = FMath::Fmod(X + H, 2 * H); return (X < 0 ? X + 2 * H : X) - H; };
	TArray<FTransform> T;
	T.Reserve(Max);
	for (int32 i = 0; i < Max; ++i)
	{
		FVector& P = Teile[i];
		P += Relativ * Dt;
		P = FVector(Um(P.X, kKasten.X), Um(P.Y, kKasten.Y), Um(P.Z, kKasten.Z));
		// Nicht durch die Kabine regnen lassen
		const bool bZeigen = i < Sichtbar && P.SizeSquared() > FMath::Square(260.0);
		T.Emplace(Q, Mitte + P, bZeigen ? Groesse : FVector::ZeroVector);
	}
	Tropfen->BatchUpdateInstancesTransforms(0, T, true, true, true);
}

void AHimWetter::Blitz(float Dt)
{
	if (DonnerIn >= 0.f && (DonnerIn -= Dt) < 0.f) bDonner = true;
	if (BlitzRest > 0.f)
	{
		BlitzRest -= Dt;
		// Flackern wie bei einem echten Mehrfachblitz
		Blitzlicht->SetIntensity(BlitzRest > 0.f ? 9000.f * FMath::Max(0.f, FMath::Sin(BlitzRest * 60.f)) * (BlitzRest / 0.35f) : 0.f);
	}
	if (!Jetzt.thunder) return;
	BlitzIn -= Dt;
	if (BlitzIn > 0.f) return;
	BlitzIn = FMath::FRandRange(4.f, 16.f);
	BlitzRest = 0.35f;
	Blitzlicht->SetRelativeRotation(FRotator(FMath::FRandRange(-80.f, -35.f), FMath::FRandRange(0.f, 360.f), 0));
	DonnerIn = FMath::FRandRange(800.f, 5000.f) / 340.f; // Schallgeschwindigkeit
}

bool AHimWetter::HoleDonner() { const bool b = bDonner; bDonner = false; return b; }

hw::Atmosphere AHimWetter::Luft(double AglM, double Platz) const
{
	return hw::AtmosphereAt(Meldung, Jetzt, AglM, Platz, Position, GetWorld()->GetTimeSeconds(), Sonne.elevationDeg);
}
