#include "HimTon.h"
#include "HimSpielinstanz.h"
#include "Components/AudioComponent.h"
#include "Engine/World.h"
#include "Kismet/GameplayStatics.h"
#include "Sound/SoundWaveProcedural.h"

void UHimTonComponent::BeginPlay()
{
	Super::BeginPlay();
	Mischer = MakeShared<FMischer, ESPMode::ThreadSafe>();
	hw::AudioInput Still;
	Still.volume = 0;
	Mischer->Synth.SetInput(Still);

	Welle = NewObject<USoundWaveProcedural>(this);
	Welle->SetSampleRate(48000);
	Welle->NumChannels = 1;
	Welle->Duration = INDEFINITELY_LOOPING_DURATION;
	Welle->SoundGroup = SOUNDGROUP_Default;
	Welle->bLooping = false;
	Welle->OnSoundWaveProceduralUnderflow.BindLambda([M = Mischer](USoundWaveProcedural* W, int32 Bedarf)
	{
		const int32 N = FMath::Max(Bedarf, 1024);
		FScopeLock L(&M->Sperre);
		M->Puffer.resize(static_cast<size_t>(N));
		M->Synth.Render(M->Puffer.data(), N);
		for (int32 s = M->Stimmen.Num() - 1; s >= 0; --s)
		{
			FMischer::FStimme& S = M->Stimmen[s];
			for (size_t i = 0; i < M->Puffer.size() && S.Ort < S.Daten.size(); ++i, ++S.Ort) M->Puffer[i] += S.Daten[S.Ort] * S.Laut;
			if (S.Ort >= S.Daten.size()) M->Stimmen.RemoveAt(s);
		}
		M->Pcm.SetNumUninitialized(N);
		for (int32 i = 0; i < N; ++i) M->Pcm[i] = static_cast<int16>(FMath::Clamp(M->Puffer[static_cast<size_t>(i)], -1.f, 1.f) * 32000.f);
		W->QueueAudio(reinterpret_cast<const uint8*>(M->Pcm.GetData()), N * static_cast<int32>(sizeof(int16)));
	});
	Ausgabe = UGameplayStatics::SpawnSound2D(this, Welle, 1.f, 1.f, 0.f, nullptr, false, false);
	if (Ausgabe) Ausgabe->bIsUISound = true; // laeuft auch bei Pause weiter (Menuetoene)
}

void UHimTonComponent::EndPlay(const EEndPlayReason::Type Grund)
{
	if (Ausgabe) Ausgabe->Stop();
	if (Welle) Welle->OnSoundWaveProceduralUnderflow.Unbind();
	Super::EndPlay(Grund);
}

void UHimTonComponent::Flug(const hw::AudioInput& I)
{
	if (!Mischer) return;
	FScopeLock L(&Mischer->Sperre);
	Mischer->Synth.SetInput(I);
}

void UHimTonComponent::Stumm()
{
	hw::AudioInput I;
	I.volume = 0;
	Flug(I);
}

void UHimTonComponent::Spiele(hw::UiSound S, float Laut)
{
	if (!Mischer) return;
	const UHimSpielinstanz* G = GetWorld()->GetGameInstance<UHimSpielinstanz>();
	FMischer::FStimme N;
	N.Daten = hw::RenderUiSound(S);
	N.Laut = Laut * (G ? G->Einstellungen.Lautstaerke : 1.f);
	FScopeLock L(&Mischer->Sperre);
	if (Mischer->Stimmen.Num() < 12) Mischer->Stimmen.Add(MoveTemp(N));
}
