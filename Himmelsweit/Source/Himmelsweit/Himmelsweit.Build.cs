using UnrealBuildTool;

public class Himmelsweit : ModuleRules
{
	public Himmelsweit(ReadOnlyTargetRules Target) : base(Target)
	{
		PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;
		PublicDependencyModuleNames.AddRange(new string[]
		{
			"Core", "CoreUObject", "Engine", "InputCore", "HimmelsweitCore", "CesiumRuntime"
		});
		PrivateDependencyModuleNames.AddRange(new string[]
		{
			"Slate", "SlateCore", "UMG", "HTTP", "ProceduralMeshComponent", "RenderCore", "RHI"
		});
	}
}
