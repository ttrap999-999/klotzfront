#pragma once
#include "CoreMinimal.h"
#include "Widgets/SLeafWidget.h"

class AHimSpielmodus;

/** Einblendungen im Flug: Werte, Missionsziel, Landebewertung, Hinweise. */
class SHimAnzeige : public SLeafWidget
{
public:
	SLATE_BEGIN_ARGS(SHimAnzeige) : _Modus(nullptr) {}
	SLATE_ARGUMENT(AHimSpielmodus*, Modus)
	SLATE_END_ARGS()

	void Construct(const FArguments& A);
	virtual FVector2D ComputeDesiredSize(float) const override { return FVector2D(1920, 1080); }
	virtual int32 OnPaint(const FPaintArgs& Args, const FGeometry& G, const FSlateRect& Cull, FSlateWindowElementList& Out, int32 Ebene, const FWidgetStyle& Stil, bool bAn) const override;

private:
	TWeakObjectPtr<AHimSpielmodus> Modus;
};
