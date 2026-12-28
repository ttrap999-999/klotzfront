#pragma once
#include "CoreMinimal.h"
#include "HimSpielmodus.h"
#include "Widgets/SCompoundWidget.h"

class SBox;
class SHimWeltkarte;
class SScrollBox;
class SVerticalBox;

/** Alle Menueseiten auf Deutsch: Freier Flug, Flugschule, Missionen, Karriere, Einstellungen, Pause, Ergebnis. */
class SHimMenue : public SCompoundWidget
{
public:
	SLATE_BEGIN_ARGS(SHimMenue) : _Modus(nullptr) {}
	SLATE_ARGUMENT(AHimSpielmodus*, Modus)
	SLATE_END_ARGS()

	void Construct(const FArguments& A);
	void PhaseGewechselt(EHimPhase P);

private:
	enum class ESeite : uint8 { Start, Schule, Missionen, Karriere, Einstellungen };

	void Aufbauen();
	TSharedRef<SWidget> Hauptmenue();
	TSharedRef<SWidget> SeiteStart();
	TSharedRef<SWidget> SeiteSchule();
	TSharedRef<SWidget> SeiteMissionen();
	TSharedRef<SWidget> SeiteKarriere();
	TSharedRef<SWidget> SeiteEinstellungen();
	TSharedRef<SWidget> Belegung();
	TSharedRef<SWidget> SeitePause();
	TSharedRef<SWidget> SeiteErgebnis();
	TSharedRef<SWidget> SeiteLaden();

	TSharedRef<SWidget> Knopf(const FString& Text, TFunction<void()> Tu, bool bBetont = false, bool bAn = true, int32 Groesse = 15);
	TSharedRef<SWidget> Auswahl(const FString& Titel, const TArray<FString>& Werte, int32 Aktiv, TFunction<void(int32)> Tu);
	TSharedRef<SWidget> Regler(const FString& Titel, float Wert, float Von, float Bis, TFunction<FString(float)> Zeige, TFunction<void(float)> Tu);
	TSharedRef<SWidget> MissionsKarte(const hw::Mission& M, const FString& Id);
	TSharedRef<SWidget> Text(const FString& T, int32 Groesse, FLinearColor F, bool bFett = false, bool bUmbruch = true);
	TSharedRef<SScrollBox> Rolle();
	TSharedRef<SWidget> Kachel(TSharedRef<SWidget> Inhalt);
	void Suche(const FString& T);
	void FlughafenGewaehlt(int32 Index);
	void Einstellung();

	UHimSpielinstanz* Spiel() const { return Modus.IsValid() ? Modus->Spiel() : nullptr; }

	TWeakObjectPtr<AHimSpielmodus> Modus;
	TSharedPtr<SBox> Rahmen;
	TSharedPtr<SHimWeltkarte> Karte;
	TSharedPtr<SVerticalBox> Trefferliste;
	/** Rollbereiche der Seite, damit die Stelle beim Neuaufbau erhalten bleibt */
	TArray<TSharedPtr<SScrollBox>> Rollen;
	FString RollSeite;
	ESeite Seite = ESeite::Start;
	EHimPhase Phase = EHimPhase::Menue;
	bool bEinstellungenInPause = false, bResetFragen = false;
	int32 WartetAuf = -1;
	FString Schluesseltext, SchluesselMeldung;
};
