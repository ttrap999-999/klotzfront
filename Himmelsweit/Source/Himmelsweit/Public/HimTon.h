#pragma once
#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "HwAudio.h"
#include "HimTon.generated.h"

class UAudioComponent;
class USoundWaveProcedural;

/** Alle Toene werden berechnet (HwAudio) - keine Aufnahmen, keine fremden Rechte. */
UCLASS()
class HIMMELSWEIT_API UHimTonComponent : public UActorComponent
{
	GENERATED_BODY()
public:
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type Grund) override;
	void Flug(const hw::AudioInput& I);
	/** Fluggeraeusche ausblenden (Menue, Pause) */
	void Stumm();
	void Spiele(hw::UiSound S, float Laut = 1.f);

private:
	/** Wird im Tonfaden benutzt, deshalb eigenstaendig und mit Sperre. */
	struct FMischer
	{
		FCriticalSection Sperre;
		hw::FlightSynth Synth{48000};
		struct FStimme { std::vector<float> Daten; size_t Ort = 0; float Laut = 1.f; };
		TArray<FStimme> Stimmen;
		std::vector<float> Puffer;
		TArray<int16> Pcm;
	};
	TSharedPtr<FMischer, ESPMode::ThreadSafe> Mischer;
	UPROPERTY() TObjectPtr<USoundWaveProcedural> Welle;
	UPROPERTY() TObjectPtr<UAudioComponent> Ausgabe;
};
