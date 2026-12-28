#include "HimWelt.h"
#include "HimFlughafen.h"
#include "HimGrafik.h"
#include "HimSchluessel.h"
#include "HimSpielinstanz.h"
#include "Cesium3DTileset.h"
#include "CesiumCartographicPolygon.h"
#include "CesiumGeoreference.h"
#include "CesiumIonRasterOverlay.h"
#include "CesiumIonServer.h"
#include "CesiumPolygonRasterOverlay.h"
#include "Engine/World.h"

namespace
{
// Kennungen bei Cesium ion
constexpr int64 kGelaende = 1;               // Cesium World Terrain
constexpr int64 kSatellit = 2;               // Satellitenbilder
constexpr int64 kGoogle3D = 2275207;         // Google Photorealistic 3D Tiles
constexpr double kUrsprungAbstand = 12000;   // m; ab hier wandert der Ursprung mit
constexpr double kPlatzLaden = 14000, kPlatzEntladen = 22000;
constexpr int32 kMaxPlaetze = 4;
} // namespace

AHimWelt::AHimWelt()
{
	PrimaryActorTick.bCanEverTick = true;
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Wurzel"));
}

void AHimWelt::Aufbauen(hw::LatLon Start)
{
	Aufgebaut = FPlatformTime::Seconds();
	bBereit = false;
	if (!Georeferenz) Georeferenz = ACesiumGeoreference::GetDefaultGeoreference(this);
	Ursprung = Beobachter = Start;
	Georeferenz->SetOriginLongitudeLatitudeHeight(FVector(Start.lon, Start.lat, 0.0));
	// Eigenes Server-Objekt: im fertigen Spiel gibt es das Editor-Objekt von Cesium nicht.
	if (!Server) Server = NewObject<UCesiumIonServer>(this);
	FlughaefenNachladen();
	if (const UHimSpielinstanz* G = GetGameInstance<UHimSpielinstanz>()) Einstellen(G->Einstellungen);
}

ACesium3DTileset* AHimWelt::ErzeugeKacheln(int64 AssetId, bool bSatellitenbild)
{
	const FString Token = FHimSchluessel::Lese(HIM_CESIUM_SCHLUESSEL);
	bOhneSchluessel = Token.IsEmpty();
	ACesium3DTileset* T = GetWorld()->SpawnActorDeferred<ACesium3DTileset>(ACesium3DTileset::StaticClass(), FTransform::Identity, this);
	T->SetMobility(EComponentMobility::Movable);
	T->SetGeoreference(Georeferenz.Get());
	T->SetCesiumIonServer(Server);
	if (bOhneSchluessel)
	{
		// Ohne Schluessel: glatte Erdkugel, damit das Spiel trotzdem startet
		T->SetTilesetSource(ETilesetSource::FromEllipsoid);
	}
	else
	{
		T->SetTilesetSource(ETilesetSource::FromCesiumIon);
		T->SetIonAccessToken(Token);
		T->SetIonAssetID(AssetId);
	}
	T->PreloadAncestors = true;
	T->PreloadSiblings = true;       // Nachbarkacheln vorab: kein Aufploppen beim Drehen
	T->ForbidHoles = true;           // nie Loecher im Boden, lieber kurz groeber
	T->LoadingDescendantLimit = 20;
	T->EnforceCulledScreenSpaceError = false;
	T->ShowCreditsOnScreen = true;   // Quellenangaben sind Pflicht (Cesium, Google)
	T->FinishSpawning(FTransform::Identity);

	if (!bOhneSchluessel && bSatellitenbild)
	{
		UCesiumIonRasterOverlay* Bild = NewObject<UCesiumIonRasterOverlay>(T, TEXT("Satellitenbild"));
		Bild->CesiumIonServer = Server;
		Bild->IonAccessToken = Token;
		// Andere Bildquelle moeglich: Zeile CESIUM_BILD_ASSET=<Nummer> in schluessel.ini
		const FString Andere = FHimSchluessel::Lese(TEXT("CESIUM_BILD_ASSET"));
		Bild->IonAssetID = Andere.IsEmpty() ? kSatellit : static_cast<int64>(FCString::Atoi(*Andere));
		Bild->SetSubTileCacheBytes(64ll * 1024 * 1024);
		T->AddInstanceComponent(Bild);
		Bild->RegisterComponent();
		Bild->Activate(true);
	}
	AusschnittEbene = NewObject<UCesiumPolygonRasterOverlay>(T, TEXT("Bahnausschnitte"));
	T->AddInstanceComponent(AusschnittEbene);
	AusschnittEbene->RegisterComponent();
	bAusschnitteNeu = true;
	return T;
}

void AHimWelt::Einstellen(const FHimEinstellungen& E)
{
	const bool bGoogle = E.Gelaende == EHimGelaende::GooglePhotorealistisch;
	if (!Aktiv || E.Gelaende != Aktuell.Gelaende)
	{
		Verwerfen(); // Hoehen unterscheiden sich zwischen den Quellen: Plaetze neu abtasten
		Aktiv = ErzeugeKacheln(bGoogle ? kGoogle3D : kGelaende, !bGoogle);
	}
	Aktuell = E;
	const FHimKachelwerte W = FHimGrafik::Kacheln(E.Qualitaet, bGoogle);
	Aktiv->SetMaximumScreenSpaceError(W.Bildschirmfehler);
	Aktiv->MaximumCachedBytes = W.Zwischenspeicher;
	Aktiv->MaximumSimultaneousTileLoads = W.GleichzeitigeLadevorgaenge;
}

void AHimWelt::Verwerfen()
{
	for (AHimFlughafen* P : Plaetze)
		if (IsValid(P)) P->Destroy();
	Plaetze.Reset();
	Ausschnitte.Reset();
	if (IsValid(Aktiv)) Aktiv->Destroy();
	Aktiv = nullptr;
	AusschnittEbene = nullptr;
	bBereit = false;
	Aufgebaut = FPlatformTime::Seconds();
}

void AHimWelt::Tick(float Dt)
{
	Super::Tick(Dt);
	if (!Georeferenz) return;

	if (hw::DistanceM(Ursprung, Beobachter) > kUrsprungAbstand)
	{
		// Origin Rebasing ueber die Georeferenz: Cesium schiebt alle verankerten Actors mit.
		const FVector Alt = NachUnreal(Beobachter, BeobachterHoehe);
		Ursprung = Beobachter;
		Georeferenz->SetOriginLongitudeLatitudeHeight(FVector(Ursprung.lon, Ursprung.lat, 0.0));
		const FVector Neu = NachUnreal(Beobachter, BeobachterHoehe);
		UrsprungVersetzt.Broadcast(FVector2D(Alt - Neu));
	}
	Seit += Dt;
	if (Seit > 1.0f)
	{
		Seit = 0.f;
		FlughaefenNachladen();
	}
	if (bAusschnitteNeu) AusschnitteErneuern();
}

void AHimWelt::FlughaefenNachladen()
{
	const UHimSpielinstanz* G = GetGameInstance<UHimSpielinstanz>();
	if (!G || !Aktiv) return;
	for (int32 i = Plaetze.Num() - 1; i >= 0; --i)
		if (!Plaetze[i] || hw::DistanceM(Plaetze[i]->Ort(), Beobachter) > kPlatzEntladen)
		{
			if (Plaetze[i]) Plaetze[i]->Destroy();
			Plaetze.RemoveAt(i);
		}
	// InRange liefert die naechsten zuerst
	const std::vector<int> Nah = G->Flughaefen.InRange(Beobachter, kPlatzLaden);
	const size_t Anzahl = FMath::Min<size_t>(Nah.size(), kMaxPlaetze);
	for (size_t n = 0; n < Anzahl; ++n)
	{
		if (FindeFlughafen(Nah[n])) continue;
		while (Plaetze.Num() >= kMaxPlaetze)
		{
			// den entferntesten Platz freigeben
			int32 Weg = 0;
			for (int32 i = 1; i < Plaetze.Num(); ++i)
				if (hw::DistanceM(Plaetze[i]->Ort(), Beobachter) > hw::DistanceM(Plaetze[Weg]->Ort(), Beobachter)) Weg = i;
			Plaetze[Weg]->Destroy();
			Plaetze.RemoveAt(Weg);
		}
		AHimFlughafen* P = GetWorld()->SpawnActor<AHimFlughafen>();
		Plaetze.Add(P);
		P->Aufbauen(this, Nah[n]);
		break; // hoechstens einer je Sekunde, damit nichts ruckelt
	}
}

AHimFlughafen* AHimWelt::FindeFlughafen(int32 Index) const
{
	for (AHimFlughafen* P : Plaetze)
		if (P && P->Index() == Index) return P;
	return nullptr;
}

void AHimWelt::AusschnittAnmelden(ACesiumCartographicPolygon* P) { Ausschnitte.AddUnique(P); bAusschnitteNeu = true; }
void AHimWelt::AusschnittAbmelden(ACesiumCartographicPolygon* P) { bAusschnitteNeu |= Ausschnitte.Remove(P) > 0; }

void AHimWelt::AusschnitteErneuern()
{
	bAusschnitteNeu = false;
	if (!IsValid(AusschnittEbene)) return;
	AusschnittEbene->Polygons.Reset();
	for (ACesiumCartographicPolygon* P : Ausschnitte)
		if (IsValid(P)) AusschnittEbene->Polygons.Add(P);
	AusschnittEbene->Refresh();
}

FVector AHimWelt::NachUnreal(hw::LatLon P, double H) const
{
	return Georeferenz ? Georeferenz->TransformLongitudeLatitudeHeightPositionToUnreal(FVector(P.lon, P.lat, H)) : FVector::ZeroVector;
}

FRotator AHimWelt::LageNachUnreal(double Kurs, double Nick, double Roll, const FVector& Ort) const
{
	// Unreal: X = Osten, Y = Sueden. Kurs 0 (Norden) ist deshalb Gierwinkel -90.
	const FRotator Lokal(Nick, Kurs - 90.0, Roll);
	return Georeferenz ? Georeferenz->TransformEastSouthUpRotatorToUnreal(Lokal, Ort) : Lokal;
}

bool AHimWelt::Bodenhoehe(hw::LatLon P, double VonHoehe, double& Hoehe) const
{
	for (const AHimFlughafen* F : Plaetze)
		if (F && F->Bodenhoehe(P, Hoehe)) return true;
	if (bOhneSchluessel) { Hoehe = 0; return true; }
	const FVector Oben = NachUnreal(P, VonHoehe + 30.0), Unten = NachUnreal(P, VonHoehe - 12000.0);
	FCollisionQueryParams Q(SCENE_QUERY_STAT(HimBoden), false);
	FHitResult Treffer;
	if (!GetWorld()->LineTraceSingleByChannel(Treffer, Oben, Unten, ECC_WorldStatic, Q)) return false;
	Hoehe = VonHoehe + 30.0 - Treffer.Distance / 100.0;
	return true;
}

float AHimWelt::Ladestand() const
{
	if (!Aktiv) return 0.f;
	if (bBereit) return 1.f;
	const UHimSpielinstanz* G = GetGameInstance<UHimSpielinstanz>();
	const int32 Naechster = G ? G->Flughaefen.Nearest(Beobachter, kPlatzLaden) : -1;
	const AHimFlughafen* Start = Naechster >= 0 ? FindeFlughafen(Naechster) : nullptr;
	const bool bPlatz = Start && Start->Fertig();
	const float K = bOhneSchluessel ? 1.f : FMath::Clamp(Aktiv->GetLoadProgress() / 100.f, 0.f, 1.f);
	const double Zeit = FPlatformTime::Seconds() - Aufgebaut;
	const bool bKeinPlatz = Naechster < 0; // z. B. mitten ueber dem Meer
	// Nach 60 s auf jeden Fall losfliegen; feinere Kacheln kommen unterwegs
	if (((bPlatz || bKeinPlatz) && K > 0.97f && Zeit > 2.0) || Zeit > 60.0) const_cast<AHimWelt*>(this)->bBereit = true;
	return bBereit ? 1.f : FMath::Min(0.99f, K * 0.7f + (bPlatz || bKeinPlatz ? 0.29f : 0.f));
}
