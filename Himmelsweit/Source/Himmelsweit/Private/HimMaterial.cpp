#include "HimMaterial.h"
#include "Materials/MaterialInterface.h"
#include "Misc/PackageName.h"

UMaterialInterface* FHimMaterial::Basis(const TCHAR* Name)
{
	const FString Pfad = FString::Printf(TEXT("/Game/Himmelsweit/Materialien/%s.%s"), Name, Name);
	if (!FPackageName::DoesPackageExist(FPackageName::ObjectPathToPackageName(Pfad))) return nullptr;
	return LoadObject<UMaterialInterface>(nullptr, *Pfad);
}

UMaterialInstanceDynamic* FHimMaterial::Neu(UObject* Besitzer, FLinearColor Farbe, float Rauheit, float Metall, float Leuchten)
{
	UMaterialInterface* B = Basis(TEXT("M_HimBasis"));
	if (!B) B = LoadObject<UMaterialInterface>(nullptr, TEXT("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"));
	UMaterialInstanceDynamic* M = UMaterialInstanceDynamic::Create(B, Besitzer);
	M->SetVectorParameterValue(TEXT("Color"), Farbe); // heisst im Engine-Material genauso
	M->SetScalarParameterValue(TEXT("Rauheit"), Rauheit);
	M->SetScalarParameterValue(TEXT("Metall"), Metall);
	M->SetScalarParameterValue(TEXT("Leuchten"), Leuchten);
	return M;
}

UMaterialInstanceDynamic* FHimMaterial::Glas(UObject* Besitzer, FLinearColor Farbe, float Deckkraft)
{
	UMaterialInterface* B = Basis(TEXT("M_HimGlas"));
	if (!B) return Neu(Besitzer, Farbe, 0.1f);
	UMaterialInstanceDynamic* M = UMaterialInstanceDynamic::Create(B, Besitzer);
	M->SetVectorParameterValue(TEXT("Color"), Farbe);
	M->SetScalarParameterValue(TEXT("Deckkraft"), Deckkraft);
	return M;
}
